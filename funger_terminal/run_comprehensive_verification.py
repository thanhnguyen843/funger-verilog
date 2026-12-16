#!/usr/bin/env python3
"""
===============================================================================
 MASTER VERIFICATION RUNNER: COMPREHENSIVE HARDWARE QUALITY GATES (7 STAGES)
 Executes all 7 audit stages corresponding to FIX_PLAN §8.2:
 1. Static RTL Synthesizability & Strict Linting Audit (all src/*.v & tb/*.v)
 2. String Length & ANSI Display Overflow Guard
 3. Bit-for-bit Co-Simulation with Python Golden Reference Model
 4. 100,000-Cycle Galois LFSR Statistical & Pity System Audit
 5. 50,000-Iteration Solo battle_top FSM Random Fuzzing & Deadlock Audit
 6. Deep Logic Suite + All 14 Solo RTL Module Unit Tests (§7.1)
 7. Adversarial Stress Test & Chaos Injection Audit on Solo battle_top
===============================================================================
"""

import glob
import os
import subprocess
import sys


UNIT_TESTBENCHES = [
    "tb_rng_unit.v",
    "tb_damage_alu.v",
    "tb_combat_resolver.v",
    "tb_enemy_unit.v",
    "tb_hero_status_unit.v",
    "tb_inventory_ram.v",
    "tb_sanity_meter_unit.v",
    "tb_character_rom.v",
    "tb_map_collision.v",
    "tb_skill_unit.v",
    "tb_item_unit.v",
    "tb_chest_unit.v",
    "tb_loot_unit.v",
    "tb_encounter_unit.v",
]


def compile_tb(tb_path, out_path, src_files):
    cmd = [
        "iverilog", "-Wall", "-g2012",
        "-I", "funger_terminal/src",
        "-I", "funger_terminal/sim",
        "-o", out_path,
        tb_path,
    ] + src_files
    res = subprocess.run(cmd, capture_output=True, text=True)
    warns = [
        line.strip()
        for line in (res.stderr or "").splitlines()
        if line.strip() and "timescale for" not in line and "The inherited timescale" not in line
    ]
    if res.returncode != 0 or warns:
        print(f"  [FAIL] Compile {tb_path} (rc={res.returncode}):")
        for w in warns:
            print(f"         {w}")
        if res.stdout:
            print(res.stdout.strip())
        return False
    return True


def run_step(step_num, title, script_cmd):
    print("\n" + "=" * 78)
    print(f" [STAGE {step_num}] {title.upper()}")
    print("=" * 78)
    res = subprocess.run(script_cmd, capture_output=False)
    return res.returncode == 0


def run_stage6_deep_and_unit_tests(src_files):
    print("\n" + "=" * 78)
    print(" [STAGE 6] DEEP LOGIC SUITE + ALL 14 SOLO RTL UNIT TESTS (§7.1)")
    print("=" * 78)

    all_ok = True

    # 6a. Deep Logic Suite
    deep_bin = "funger_terminal/sim/deep_test.out"
    if not compile_tb("funger_terminal/tb/tb_deep_logic_suite.v", deep_bin, src_files):
        all_ok = False
    else:
        res = subprocess.run(["vvp", deep_bin], capture_output=False)
        if res.returncode != 0:
            all_ok = False

    # 6b. All §7.1 Solo RTL unit tests
    print("\n[*] Running all 14 Solo RTL unit testbenches (-Wall -g2012)...")
    for tb_name in UNIT_TESTBENCHES:
        tb_path = os.path.join("funger_terminal/tb", tb_name)
        out_bin = os.path.join("funger_terminal/sim", tb_name.replace(".v", ".out"))
        if not os.path.exists(tb_path):
            print(f"  [FAIL] Missing unit testbench: {tb_path}")
            all_ok = False
            continue
        if not compile_tb(tb_path, out_bin, src_files):
            all_ok = False
            continue
        res = subprocess.run(["vvp", out_bin], capture_output=True, text=True)
        last_lines = [ln.strip() for ln in (res.stdout or "").splitlines() if ln.strip() and "$finish" not in ln]
        summary = last_lines[-1] if last_lines else f"rc={res.returncode}"
        if res.returncode == 0:
            print(f"  [PASS] {tb_name:<26} -> {summary}")
        else:
            print(f"  [FAIL] {tb_name:<26} (rc={res.returncode})")
            if res.stdout:
                print(res.stdout.strip())
            if res.stderr:
                print(res.stderr.strip())
            all_ok = False

    return all_ok


def main():
    # Keep stage banners in order with child-process output when stdout is redirected (CI logs)
    sys.stdout.reconfigure(line_buffering=True)
    print("*" * 78)
    print("    FEAR & HUNGER: ADVANCED HARDWARE VERIFICATION SUITE (7 GATES)     ")
    print("       Standards: DO-254 / OpenTitan RISC-V / Golden Reference Model  ")
    print("*" * 78)

    base_dir = os.path.dirname(os.path.abspath(__file__))
    repo_dir = os.path.abspath(os.path.join(base_dir, ".."))
    os.chdir(repo_dir)

    os.makedirs("funger_terminal/sim", exist_ok=True)
    src_files = sorted(glob.glob("funger_terminal/src/*.v"))

    fuzz_bin = "funger_terminal/sim/fuzz_sim.out"
    chaos_bin = "funger_terminal/sim/chaos_test.out"

    results = []
    all_passed = True

    # Stages 1-4: Python audit suites
    for s_num, s_title, s_cmd in [
        (1, "Static Synthesizability & Strict Compiler Linting", [sys.executable, "funger_terminal/audit_hardware_linter.py"]),
        (2, "String Overflow Guard & ANSI Escape Integrity", [sys.executable, "funger_terminal/audit_string_overflow.py"]),
        (3, "Bit-for-bit Python Golden Reference Co-Simulation", [sys.executable, "funger_terminal/audit_damage_accounting.py"]),
        (4, "100,000-Cycle LFSR Statistical & Pity System Proof", [sys.executable, "funger_terminal/audit_rng_pity.py"]),
    ]:
        ok = run_step(s_num, s_title, s_cmd)
        results.append((s_num, s_title, ok))
        if not ok:
            all_passed = False

    # Stage 5: 50k FSM Fuzzer on Solo battle_top
    print("\n" + "=" * 78)
    print(" [STAGE 5] 50,000-ITERATION FSM RANDOM FUZZING & DEADLOCK AUDIT")
    print("=" * 78)
    ok5 = compile_tb("funger_terminal/tb/tb_fsm_fuzzer.v", fuzz_bin, src_files)
    if ok5:
        ok5 = subprocess.run(["vvp", fuzz_bin], capture_output=False).returncode == 0
    results.append((5, "50,000-Iteration FSM Random Fuzzing & Deadlock Audit", ok5))
    if not ok5:
        all_passed = False

    # Stage 6: Deep Logic Suite + 14 Solo RTL Unit Tests
    ok6 = run_stage6_deep_and_unit_tests(src_files)
    results.append((6, "Deep Logic Suite & 14 Solo RTL Unit Tests", ok6))
    if not ok6:
        all_passed = False

    # Stage 7: Adversarial Stress Test & Chaos Injection Audit
    print("\n" + "=" * 78)
    print(" [STAGE 7] ADVERSARIAL STRESS TEST & CHAOS INJECTION AUDIT")
    print("=" * 78)
    ok7 = compile_tb("funger_terminal/tb/tb_adversarial_chaos.v", chaos_bin, src_files)
    if ok7:
        ok7 = subprocess.run(["vvp", chaos_bin], capture_output=False).returncode == 0
    results.append((7, "Adversarial Stress Test & Chaos Injection Audit", ok7))
    if not ok7:
        all_passed = False

    print("\n" + "=" * 78)
    print("                   EXECUTIVE VERIFICATION SUMMARY (7 GATES)           ")
    print("=" * 78)
    for s_num, s_title, ok in results:
        status_tag = "[PASS 100%]" if ok else "[FAILED]"
        print(f"  Stage {s_num}: {s_title:<55} {status_tag}")
    print("=" * 78)

    if all_passed:
        print(">>> ALL 7 VERIFICATION GATES PASSED! <<<")
        return 0
    else:
        print(">>> ONE OR MORE OF THE 7 VERIFICATION GATES FAILED. INSPECT LOGS ABOVE. <<<")
        return 1


if __name__ == "__main__":
    sys.exit(main())
