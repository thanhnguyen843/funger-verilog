#!/usr/bin/env python3
"""
===============================================================================
 AUDIT SCRIPT 1: HARDWARE SYNTHESIZABILITY & LINTING AUDIT (FIX_PLAN §8.1)
 Corresponds to: STAGE 1 (Static Synthesizability & Strict Compiler Linting)
 - Dynamically scans ALL funger_terminal/src/*.v and funger_terminal/tb/*.v.
 - Strips block comments, line comments, and string literals before every regex.
 - src/: fails on non-power-of-2 DIV, MOD, $random/$urandom, hierarchical a.b,
         simulation-only constructs ($display/$write/$fgetc/$fscanf/$fflush/
         $finish/#delay/===/!==), and initial blocks.
 - tb/:  fails on hierarchical a.b; fails on $random/$urandom in tb_play.v.
 - tb_play.v: must instantiate exactly one module (battle_top) and must not
              assign to any game-state register in the deny-list.
 - Runs iverilog -Wall -g2012 across tb_play.v + all src/*.v (0 warnings).
===============================================================================
"""

import glob
import os
import re
import subprocess
import sys

RE_DIV = re.compile(r"/\s*([A-Za-z0-9_'\$]+)")
RE_MOD = re.compile(r"%\s*([A-Za-z0-9_'\$]+)")
RE_RANDOM = re.compile(r"\$(random|urandom)\b")
RE_HIER = re.compile(r"\b([A-Za-z_]\w*)\.([A-Za-z_]\w*)\b")
RE_SIMONLY = re.compile(r"\$(display|write|fgetc|fscanf|fflush|finish)\b|#\s*\d|===|!==")
RE_INITIAL = re.compile(r"\binitial\b")

POW2_DIVISOR_RE = re.compile(
    r"^(1|2|4|8|16|32|64|128|256|\d+'d(1|2|4|8|16|32|64|128|256))$"
)

TB_PLAY_DENY_ASSIGN_RE = re.compile(
    r"(?:^|[;\s])("
    r"hero_hp|hero_max_hp|hero_mind|hero_max_mind|hero_hunger|hero_tox|"
    r"enemy_hp|cur_enemy_hp|bag_\w*|keys|cleared_mask|encountered_mask|"
    r"step_count|kills|chests_looted|"
    r"limb_head|limb_torso|limb_arm_r|limb_arm_l|limb_legs"
    r")\s*(?:<=|=(?!=))"
)


def strip_comments_and_strings(text):
    """Strip /*...*/ comments (preserving line numbers), //... comments, and string literals."""
    def _replace_block(m):
        return "\n" * m.group(0).count("\n")

    no_block = re.sub(r"/\*.*?\*/", _replace_block, text, flags=re.S)
    stripped_lines = []
    for idx, raw_line in enumerate(no_block.splitlines(), 1):
        # Remove strings first so // inside a string does not eat code, then remove // comments
        no_str = re.sub(r'"([^"\\]|\\.)*"', '""', raw_line)
        no_cmt = re.sub(r"//.*$", "", no_str)
        stripped_lines.append((idx, no_cmt.strip()))
    return stripped_lines


def check_src_file(filepath):
    errors = []
    with open(filepath, "r", encoding="utf-8", errors="ignore") as f:
        text = f.read()

    for idx, code in strip_comments_and_strings(text):
        if not code or code.startswith("`timescale"):
            continue

        # 1. Non-power-of-2 division
        for m in RE_DIV.finditer(code):
            divisor = m.group(1)
            if not POW2_DIVISOR_RE.match(divisor):
                errors.append(f"Line {idx}: Forbidden hardware division by '{divisor}' -> {code}")

        # 2. Modulo operator
        for m in RE_MOD.finditer(code):
            errors.append(f"Line {idx}: Forbidden hardware modulo by '{m.group(1)}' -> {code}")

        # 3. $random / $urandom
        for m in RE_RANDOM.finditer(code):
            errors.append(f"Line {idx}: Forbidden simulation RNG '{m.group(0)}' -> {code}")

        # 4. Hierarchical references (a.b)
        for m in RE_HIER.finditer(code):
            errors.append(f"Line {idx}: Forbidden hierarchical access '{m.group(0)}' -> {code}")

        # 5. Simulation-only constructs
        for m in RE_SIMONLY.finditer(code):
            errors.append(f"Line {idx}: Forbidden simulation-only construct '{m.group(0)}' -> {code}")

        # 6. initial blocks in synthesizable RTL
        if RE_INITIAL.search(code):
            errors.append(f"Line {idx}: Forbidden 'initial' block in synthesizable RTL -> {code}")

    return errors


def check_tb_file(filepath, src_module_names):
    errors = []
    is_tb_play = os.path.basename(filepath) == "tb_play.v"
    with open(filepath, "r", encoding="utf-8", errors="ignore") as f:
        text = f.read()

    stripped = strip_comments_and_strings(text)
    full_clean = "\n".join(code for _, code in stripped)

    for idx, code in stripped:
        if not code or code.startswith("`timescale"):
            continue

        # Hierarchical access forbidden across all tb/*.v
        for m in RE_HIER.finditer(code):
            errors.append(f"Line {idx}: Forbidden hierarchical access '{m.group(0)}' -> {code}")

        if is_tb_play:
            for m in RE_RANDOM.finditer(code):
                errors.append(f"Line {idx}: Forbidden RNG '{m.group(0)}' in tb_play.v -> {code}")

            for m in TB_PLAY_DENY_ASSIGN_RE.finditer(code):
                errors.append(
                    f"Line {idx}: Forbidden game-state assignment to '{m.group(1)}' in tb_play.v -> {code}"
                )

    if is_tb_play:
        # Verify tb_play.v instantiates exactly one module and it is battle_top
        mod_alt = "|".join(sorted((re.escape(m) for m in src_module_names), key=len, reverse=True))
        inst_re = re.compile(rf"\b({mod_alt})\s+(?:#\s*\([^)]*\)\s*)?([A-Za-z_]\w*)\s*\(")
        instances = [(m.group(1), m.group(2)) for m in inst_re.finditer(full_clean)]
        if len(instances) != 1 or instances[0][0] != "battle_top":
            errors.append(
                f"tb_play.v must instantiate exactly one module 'battle_top', found: {instances}"
            )

    return errors


def collect_src_module_names(src_files):
    names = set()
    mod_re = re.compile(r"\bmodule\s+([A-Za-z_]\w*)\b")
    for sf in src_files:
        with open(sf, "r", encoding="utf-8", errors="ignore") as f:
            for _, code in strip_comments_and_strings(f.read()):
                m = mod_re.search(code)
                if m:
                    names.add(m.group(1))
    return names


def run_iverilog_strict_lint(src_files):
    print("[*] Running strict compiler linting (iverilog -Wall -g2012)...")
    os.makedirs("funger_terminal/sim", exist_ok=True)
    out_bin = "funger_terminal/sim/lint_check.out"
    cmd = [
        "iverilog", "-Wall", "-g2012",
        "-I", "funger_terminal/src", "-I", "funger_terminal/sim",
        "-o", out_bin,
        "funger_terminal/tb/tb_play.v",
    ] + src_files

    res = subprocess.run(cmd, capture_output=True, text=True)
    if os.path.exists(out_bin):
        try:
            os.remove(out_bin)
        except OSError:
            pass

    lint_warnings = []
    if res.stderr:
        for line in res.stderr.strip().splitlines():
            line_str = line.strip()
            if line_str and "timescale for" not in line_str and "The inherited timescale" not in line_str:
                lint_warnings.append(line_str)
    return res.returncode, lint_warnings


def main():
    base_dir = os.path.dirname(os.path.abspath(__file__))
    repo_dir = os.path.abspath(os.path.join(base_dir, ".."))
    os.chdir(repo_dir)

    print("=" * 70)
    print(" [STAGE 1] STATIC HARDWARE SYNTHESIZABILITY & LINTING AUDIT")
    print("=" * 70)

    src_files = sorted(glob.glob("funger_terminal/src/*.v"))
    tb_files = sorted(glob.glob("funger_terminal/tb/*.v"))
    src_module_names = collect_src_module_names(src_files)

    total_errors = 0
    print(f"[*] Auditing ALL {len(src_files)} RTL files in funger_terminal/src/*.v...")
    for sf in src_files:
        rel_path = os.path.relpath(sf)
        errs = check_src_file(sf)
        if errs:
            print(f"  [FAIL] {rel_path}: {len(errs)} violation(s) found!")
            for e in errs:
                print(f"         - {e}")
            total_errors += len(errs)
        else:
            print(f"  [PASS] {rel_path}")

    print(f"[*] Auditing ALL {len(tb_files)} testbenches in funger_terminal/tb/*.v...")
    for tf in tb_files:
        rel_path = os.path.relpath(tf)
        errs = check_tb_file(tf, src_module_names)
        if errs:
            print(f"  [FAIL] {rel_path}: {len(errs)} violation(s) found!")
            for e in errs:
                print(f"         - {e}")
            total_errors += len(errs)
        else:
            print(f"  [PASS] {rel_path}")

    ret, compiler_warns = run_iverilog_strict_lint(src_files)
    if ret != 0:
        print("  [FAIL] Compiler reported compilation errors!")
        for w in compiler_warns:
            print(f"         {w}")
        total_errors += 1
    elif compiler_warns:
        print(f"  [FAIL] Compiler reported {len(compiler_warns)} warning(s) under -Wall -g2012!")
        for w in compiler_warns:
            print(f"         - {w}")
        total_errors += len(compiler_warns)
    else:
        print("  [PASS] Compiler completed with 0 errors and 0 warnings.")

    print("-" * 70)
    if total_errors == 0:
        print(">>> STAGE 1 RESULT: 100% PASS (SYNTHESIZABLE RTL & CLEAN TB SHELL) <<<")
        return 0
    else:
        print(f">>> STAGE 1 RESULT: FAILED ({total_errors} violation(s) found) <<<")
        return 1


if __name__ == "__main__":
    sys.exit(main())
