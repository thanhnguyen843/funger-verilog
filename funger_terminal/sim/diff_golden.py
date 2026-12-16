#!/usr/bin/env python3
"""
Golden-Trace Comparator (FIX_PLAN_CODE_solo_rtl.md §7.3, Member 5)
Compares replayed solo-RTL traces against Phase 0 golden logs:
  sim/golden_solo_run1.log  (Normal-mode win with Cahara)
  sim/golden_solo_run2.log  (Hard-mode death with Enki)
  sim/golden_solo_run3.log  (Pity Safety Net Key run with Enki)
"""

import csv
import os
import sys

SIM_DIR = os.path.dirname(os.path.abspath(__file__))


def load_csv(path):
    with open(path, "r", encoding="utf-8", newline="") as f:
        return list(csv.DictReader(f))


def check_scenario_invariants(label, rows):
    states = {int(r["state"]) for r in rows}
    max_kills = max((int(r["kills"]) for r in rows), default=0)
    max_keys = max((int(r["keys"]) for r in rows), default=0)
    if "run1" in label and 8 not in states:
        print(f"  [FAIL] {label}: §7.3 Run 1 must reach GS_VICTORY (state=8), saw states={sorted(states)}")
        return False
    if "run2" in label and 9 not in states:
        print(f"  [FAIL] {label}: §7.3 Run 2 must reach GS_GAME_OVER (state=9), saw states={sorted(states)}")
        return False
    if "run3" in label and (max_kills < 3 or max_keys < 1):
        print(f"  [FAIL] {label}: §7.3 Run 3 must trigger Pity Key (kills>=3, keys>=1), saw max_kills={max_kills}, max_keys={max_keys}")
        return False
    return True


def compare_run(golden_path, replay_path, max_diffs=15):
    g_rows = load_csv(golden_path)
    r_rows = load_csv(replay_path)
    diffs = []
    n = min(len(g_rows), len(r_rows))
    for i in range(n):
        changed = []
        for col in g_rows[i].keys():
            if g_rows[i][col] != r_rows[i].get(col):
                changed.append(f"{col}: {g_rows[i][col]} -> {r_rows[i].get(col)}")
        if changed:
            diffs.append((i + 2, g_rows[i]["step"], g_rows[i]["state"], changed))
    base = os.path.basename(golden_path)
    print(f"=== {base} vs {os.path.basename(replay_path)} ===")
    print(f"  Rows: golden={len(g_rows)}, replay={len(r_rows)}, differing_rows={len(diffs)}")
    for line_no, step, st, changed in diffs[:max_diffs]:
        print(f"  L{line_no} (step={step}, state={st}): " + ", ".join(changed))
    if len(diffs) > max_diffs:
        print(f"  ... ({len(diffs) - max_diffs} more differing rows)")
    inv_ok = check_scenario_invariants(base, r_rows)
    return len(diffs) == 0 and len(g_rows) == len(r_rows) and inv_ok


def main():
    if len(sys.argv) == 3:
        ok = compare_run(sys.argv[1], sys.argv[2])
        return 0 if ok else 1
    all_ok = True
    for idx in (1, 2, 3):
        g = os.path.join(SIM_DIR, f"golden_solo_run{idx}.log")
        r = os.path.join(SIM_DIR, f"replay_solo_run{idx}.log")
        if not os.path.exists(r):
            print(f"[SKIP] {os.path.basename(r)} not found (run tb_golden_replay first).")
            all_ok = False
            continue
        if not compare_run(g, r):
            all_ok = False
    return 0 if all_ok else 1


if __name__ == "__main__":
    sys.exit(main())
