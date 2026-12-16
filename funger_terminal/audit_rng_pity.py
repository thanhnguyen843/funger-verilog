#!/usr/bin/env python3
"""
===============================================================================
 AUDIT SCRIPT 4: STATISTICAL LFSR & PITY SYSTEM AUDIT (100,000 ROLLS, FIX_PLAN §8.3)
 Corresponds to: STAGE 4 (100,000-Cycle Galois LFSR Statistical & Pity Proof)
 - Models rng_unit.v 32-clock hardware burst (polynomial x^32+x^22+x^2+x+1,
   mask 0x0040_0007, zero-recovery 0xACE1_5729, game seed 0x5A82_7999).
 - Evaluates 50/50 Coin Flip Distribution (Chi-Square df=1, 95% critical: 3.84).
 - Evaluates rand_pct [0..99] Uniformity (10-decile Chi-Square) and prints the
   measured lag-1 autocorrelation |r1| over 100,000 rolls (fails if >= 0.05).
 - Models and proves the Solo RTL Pity rule (§2, §3.13, loot_unit.v) with key
   cap 3 under 0% random luck across 10 kills and all 256 8-kill sequences.
===============================================================================
"""

import sys


def step_lfsr_burst_32(lfsr_state):
    """Exact software model of one 32-clock roll_req burst in rng_unit.v."""
    for _ in range(32):
        if lfsr_state == 0:
            lfsr_state = 0xACE15729
        elif (lfsr_state >> 31) & 1:
            lfsr_state = ((lfsr_state << 1) & 0xFFFFFFFF) ^ 0x00400007
        else:
            lfsr_state = (lfsr_state << 1) & 0xFFFFFFFF
    return lfsr_state


def simulate_galois_lfsr_100k(num_rolls=100000, seed=0x5A827999):
    lfsr_state = seed if seed != 0 else 0xACE15729

    coin_flips = []
    pct_rolls = []
    monster_rolls = []

    for _ in range(num_rolls):
        lfsr_state = step_lfsr_burst_32(lfsr_state)

        # 1. Coin flip: bit 0
        coin_flips.append(lfsr_state & 1)

        # 2. Lemire scaling for [0..99]: (lfsr[15:0] * 100) >> 16
        rand_16 = lfsr_state & 0xFFFF
        rand_pct = (rand_16 * 100) >> 16
        pct_rolls.append(rand_pct)

        # 3. Monster ID scaling matching rng_unit.v: (lfsr[7:0] * 36) >> 8 + 1 (23 -> 24)
        raw_mon = (((lfsr_state & 0xFF) * 36) >> 8) + 1
        rand_mon_id = 24 if raw_mon == 23 else raw_mon
        monster_rolls.append(rand_mon_id)

    return coin_flips, pct_rolls, monster_rolls


def compute_autocorrelation_lag1(series):
    n = len(series)
    mean = sum(series) / n
    var = sum((x - mean) ** 2 for x in series)
    if var == 0:
        return 0.0
    cov = sum((series[i] - mean) * (series[i + 1] - mean) for i in range(n - 1))
    return cov / var


def chi_square_goodness_of_fit(counts, expected_per_bin):
    return sum(((obs - expected_per_bin) ** 2) / expected_per_bin for obs in counts)


def solo_loot_key_gain(drops_key, elite, mon_id, keys, kills_after, rand_pct):
    """Exact model of loot_unit.v (§2, §3.13) key gain with key cap 3."""
    base_key = 0
    if drops_key and keys < 3:
        base_key = 1
    elif elite or mon_id == 23:
        if rand_pct < 60 and keys < 3:
            base_key = 1
    else:
        if rand_pct < 25 and keys < 3:
            base_key = 1

    k_after = keys + base_key
    kills_left = 0 if kills_after >= 10 else (10 - kills_after)
    keys_needed = 3 - k_after

    pity_key = 0
    if k_after < 3:
        if (
            (kills_left <= keys_needed)
            or (kills_after >= 3 and k_after == 0)
            or (kills_after >= 6 and k_after <= 1)
            or (kills_after >= 8 and k_after <= 2)
        ):
            pity_key = 1

    return base_key + pity_key, pity_key == 1


def test_pity_system_solo_proof():
    print("[*] Proving Solo RTL Pity rule (§2, §3.13) under 0% random luck (r >= 60)...")

    # 1. Canonical 10-monster worst-case run (all normal, r=99 -> no random drops)
    keys = 0
    milestones = {}
    for kills in range(1, 11):
        gain, pity_fired = solo_loot_key_gain(False, False, 1, keys, kills, 99)
        keys += gain
        if keys > 3:
            return False, "Key count exceeded cap 3"
        if pity_fired:
            milestones[kills] = keys

    if milestones != {3: 1, 6: 2, 8: 3} or keys != 3:
        return False, f"Unexpected milestones {milestones}, final keys={keys}"

    # 2. Exhaustive proof across all 2^8 = 256 normal/elite sequences of 8 kills with r >= 60
    for r in (60, 75, 99):
        for seq in range(256):
            k = 0
            for step_i in range(1, 9):
                is_el = bool((seq >> (step_i - 1)) & 1)
                gain, _ = solo_loot_key_gain(False, is_el, 23 if is_el else 1, k, step_i, r)
                k += gain
                if k > 3:
                    return False, f"Key cap violated in seq={seq}, step={step_i}"
            if k != 3:
                return False, f"Failed to reach 3 keys by kill 8 in seq={seq}, r={r} (got {k})"

    # 3. Verify key cap at 3 even on boss kills when already holding 3 keys
    for drops_key in (False, True):
        for elite in (False, True):
            for r in (0, 24, 59, 99):
                gain, _ = solo_loot_key_gain(drops_key, elite, 20 if drops_key else 1, 3, 10, r)
                if gain != 0:
                    return False, "Key gain must be 0 when already holding 3 keys"

    return True, "Keys guaranteed at kills 3/6/8 (all 768 worst-case 8-kill sequences -> 3/3 keys, cap <= 3)"


def main():
    print("=" * 70)
    print(" [STAGE 4] STATISTICAL LFSR (32-STEP BURST) & SOLO PITY AUDIT")
    print("=" * 70)

    print("[*] Generating 100,000 rolls of 32-bit Galois LFSR (32 clocks/roll, seed=0x5A827999)...")
    coin_flips, pct_rolls, monster_rolls = simulate_galois_lfsr_100k(100000, seed=0x5A827999)

    # 1. 50/50 Coin Flip Analysis
    heads = sum(coin_flips)
    tails = len(coin_flips) - heads
    pct_heads = (heads / len(coin_flips)) * 100.0
    chi2_coin = chi_square_goodness_of_fit([heads, tails], 50000)
    print(f"  [*] Coin-Flip: {heads} Heads ({pct_heads:.2f}%), {tails} Tails")
    print(f"      Chi-Square Stat: {chi2_coin:.3f} (Critical df=1, 95%: 3.84)")
    coin_pass = chi2_coin < 3.84

    # 2. rand_pct Range & Decile Uniformity Analysis
    pct_in_range = all(0 <= p <= 99 for p in pct_rolls)
    deciles = [0] * 10
    for p in pct_rolls:
        deciles[p // 10] += 1
    chi2_pct = chi_square_goodness_of_fit(deciles, 10000)
    print(f"  [*] rand_pct [0..99] Range Check: {'PASS' if pct_in_range else 'FAIL'} (10-decile Chi2={chi2_pct:.2f}, Critical df=9 99%: 21.67)")
    pct_pass = pct_in_range and chi2_pct < 21.67

    # 3. Monster ID Range Check (1..36, never 23)
    mon_valid = all(1 <= m <= 36 and m != 23 for m in monster_rolls)
    print(f"  [*] rand_monster_id [1..36, !=23] Check: {'PASS' if mon_valid else 'FAIL'}")

    # 4. Lag-1 Autocorrelation Analysis (§8.3: print |r1| and fail if >= 0.05)
    r1 = compute_autocorrelation_lag1(pct_rolls)
    abs_r1 = abs(r1)
    autocorr_pass = abs_r1 < 0.05
    print(f"  [*] Measured Lag-1 Autocorrelation of rand_pct (100,000 rolls): r1 = {r1:+.6f}, |r1| = {abs_r1:.6f}")
    print(f"      Spec Q9 Threshold (|r1| < 0.05): {'PASS' if autocorr_pass else 'FAIL'}")

    # 5. Solo Pity System Proof
    pity_pass, pity_msg = test_pity_system_solo_proof()
    print(f"  [*] Solo Pity System Proof: {'PASS' if pity_pass else 'FAIL'} ({pity_msg})")

    print("-" * 70)
    if coin_pass and pct_pass and mon_valid and autocorr_pass and pity_pass:
        print(">>> STAGE 4 RESULT: 100% PASS STATISTICAL LFSR & SOLO PITY AUDIT! <<<")
        return 0
    else:
        print(">>> STAGE 4 RESULT: AUDIT FAILED! <<<")
        return 1


if __name__ == "__main__":
    sys.exit(main())
