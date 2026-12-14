# Formal Verification Specification (v1.0) — Funger Hardware Engine

> **Mục tiêu:** Định nghĩa đầy đủ 100% các tiêu chí "lỗi" và "bất biến đúng" cho hệ thống Verilog RTL tại `funger_terminal/src/`, làm căn cứ để trình kiểm chứng hình thức (SymbiYosys + Z3/Bitwuzla) chứng minh toán học trên **mọi chuỗi đầu vào có độ dài bất kỳ** (bao quát hoàn toàn trường hợp $\le 64\text{ MB}$ lẫn vô hạn chu kỳ).

---

## Tổng Quan 8 Lớp Tiêu Chí Kiểm Chứng

Một thiết kế được coi là **đạt chuẩn không lỗi** khi và chỉ khi thỏa mãn đồng thời cả **8 lớp tiêu chí** dưới đây:

| Lớp | Tên Lớp Tiêu Chí | Bản chất Toán học | Công cụ / Thuật toán |
| :---: | :--- | :--- | :--- |
| **L1** | Tiền điều kiện Đầu vào (Input Contracts) | `assume` | Yosys / SBY |
| **L2** | An toàn Phần cứng & Không Crash (Hardware Safety) | `assert` (Safety) | BMC + IC3/PDR |
| **L3** | Chính xác Số học & Bão hòa (Arithmetic & Bounds) | `assert` (Bit-Vector) | SMT (`z3` / `bitwuzla`) |
| **L4** | Bất biến Hành vi theo Kế hoạch (Behavioral Spec) | `assert` (Invariant) | k-Induction / PDR |
| **L5** | Luật Bảo toàn & Đơn điệu (Conservation & Monotonicity) | `assert` (Temporal) | IC3/PDR |
| **L6** | Đồng bộ Giao tiếp & Tranh chấp Đồng thời (Concurrency) | `assert` (Arbitration) | BMC + PDR |
| **L7** | Tính Sống & Khả năng Đạt đích (Liveness & Reachability) | `cover` + Liveness | `sby` cover / ABC |
| **L8** | Tính Xác định & Tương đương Tổng hợp (Determinism) | Equivalence / Lint | Yosys `equiv` / `proc` |

---

## Lớp 1: Tiền Điều Kiện Đầu Vào (Input Contracts — `assume`)

Trình kiểm chứng hình thức thử mọi tổ hợp bit có thể ở cổng vào. Để tránh báo lỗi giả (spurious counterexamples) do đầu vào phi vật lý, các giả định sau là bắt buộc:

1. **Kỷ luật Reset (`rst_n`):**
   - Trong chu kỳ khởi tạo đầu tiên (`$initstate`), `rst_n == 0` để mọi thanh ghi đồng bộ về trạng thái gốc xác định.
   - Sau khi giải reset (`rst_n == 1`), không kích hoạt xung `step_en` đồng thời khi `rst_n == 0`.
2. **Miền giá trị Enum hợp lệ:**
   - `limb_target` $\in \{0, 1, 2, 3, 4\}$ (`LIMB_TORSO`..`LIMB_LEGS`).
   - `p1_action`, `p2_action` $\in \{0, 1, 2, 3\}$.
   - `stance_select` $\in \{0, 1, 2, 3\}$.
   - `enemy_archetype` $\in \{0, 1, 2, 3\}$.
3. **Ràng buộc di chuyển bản đồ (`collision_unit.v`):**
   - `dir_dx, dir_dy` $\in \{-1, 0, 1\}$ và $|\text{dir\_dx}| + |\text{dir\_dy}| \le 1$ (chỉ đi 4 hướng trực giao hoặc đứng yên, không dịch chuyển tức thời).
   - Tọa độ hiện tại `curr_x` $\in [0, 35]$, `curr_y` $\in [0, 19]$.
4. **Ràng buộc xung điều khiển đơn chu kỳ (`inventory_ram.v`, `sanity_meter_unit.v`):**
   - `draft_load_en` không kích hoạt đồng thời với `hp_update_en` hoặc `item_consume_en` trong cùng 1 chu kỳ nạp đội hình.
   - `target_char_idx` $\in \{0, 1, 2, 3\}$.

---

## Lớp 2: An Toàn Phần Cứng & Không Crash (Hardware Safety — `assert`)

1. **Zero X/Z Propagation:**
   - Sau khi `rst_n == 1`, không có thanh ghi nội hay cổng ngõ ra điều khiển nào mang giá trị bất định `X` hoặc trở kháng cao `Z`.
2. **Zero Unintended Latches:**
   - Mọi khối tổ hợp `always @(*)` (trong `battle_fsm.v`, `damage_alu.v`, `collision_unit.v`, `rng_unit.v`, `tactical_stance_unit.v`) phải gán giá trị mặc định cho tất cả biến ngõ ra trên mọi nhánh `if`/`case`.
3. **FSM An toàn & Không Deadlock (`battle_fsm.v`):**
   - `state` $\in \{0, 1, 2, 3, 4, 5\}$ (`STATE_INIT`..`STATE_END`) tại mọi chu kỳ sau reset. Không bao giờ rơi vào `3'd6`, `3'd7`.
   - Khi `state == STATE_CHECK && battle_finished == 1 && step_en == 1` $\implies$ chu kỳ tiếp theo `state == STATE_END`.
   - Khi `state == STATE_END` $\implies$ mọi chu kỳ tiếp theo (khi `rst_n == 1`) giữ nguyên `state == STATE_END`.
4. **PRNG Chống Khóa Toàn 0 (`rng_unit.v`):**
   - Nếu `lfsr_val == 32'd0` và `step_en == 1`, chu kỳ kế tiếp bắt buộc `lfsr_val == 32'hACE1_5729` (không được kẹt ở `0` quá 1 chu kỳ).
5. **An toàn Biên Bộ Nhớ / Bit-Vector (`collision_unit.v`):**
   - Chỉ được phép truy cập `cleared_mask[target_idx]` khi đồng thời thỏa `0 <= target_x < 36` và `0 <= target_y < 20` (cấm aliasing chỉ số hàng khi `target_x < 0` hoặc `target_x >= 36`).

---

## Lớp 3: Chính Xác Số Học & Bão Hòa (Arithmetic & Range Bounds — `assert`)

1. **Phép cộng bão hòa 8-bit ($\text{sat\_add}_8$):**
   - Mọi phép cộng bão hòa phải được tính trên $\ge 9\text{ bit}$ (`{1'b0, a} + {1'b0, b}`) trước khi so sánh với `9'd255`, bảo đảm kết quả luôn bằng $\min(255, a + b)$, tuyệt đối không quay vòng $\pmod{256}$.
   - *Điểm cần vá đã phát hiện khi đối chiếu code:* `inventory_ram.v` (dòng 119, 124, 139, 141, 143) đang cộng 8-bit trực tiếp với `8'd255` nên bị tràn mod 256.
2. **Phép trừ bão hòa 8-bit ($\text{sat\_sub}_8$):**
   - Kết quả luôn bằng $\max(0, a - b)$, tuyệt đối không underflow từ `0` vòng lên `255`.
3. **Miền giá trị ngõ ra hợp lệ:**
   - `rng_unit.v`: $0 \le \text{rand\_pct} \le 99$; $1 \le \text{rand\_monster\_id} \le 36$ và $\text{rand\_monster\_id} \ne 23$.
   - `sanity_meter_unit.v`: $0 \le \text{mind\_level} \le 100$; $0 \le \text{hunger\_level} \le 100$.
   - `tactical_stance_unit.v`: $\text{eff\_atk} \ge 1$ và $\text{eff\_def} \ge 1$ ở mọi stance.
   - `damage_alu.v`: Phép nhân `p1_curr_hp * 77` không tràn trước khi dịch phải `>> 8`.

---

## Lớp 4: Bất Biến Hành Vi Theo Kế Hoạch (Behavioral Invariants — `assert`)

1. **`inventory_ram.v` (Đội hình & Kho đồ):**
   - $\forall i \in \{0..3\}: 0 \le \text{char}_i\text{\_hp} \le \text{char}_i\text{\_max\_hp}$.
   - `team_all_fainted == 1` $\iff \bigwedge_{i=0}^{3} (\text{char}_i\text{\_hp} == 8'd0)$.
   - Khi `draft_load_en == 1`, ở chu kỳ kế tiếp `active_idx_out == 2'd0` và $\text{char}_i\text{\_hp} == \text{char}_i\text{\_max\_hp}$.
2. **`damage_alu.v` (Logic Giao tranh):**
   - Nếu `enemy_archetype == ARCHETYPE_SPECTRAL`, `raw_dmg_1to2 == 8'd0`.
   - Nếu `enemy_archetype == ARCHETYPE_ARMORED`, `raw_dmg_1to2 == 8'd2`.
   - Nếu `p1_action == ACTION_DEFEND && p2_action == ACTION_DEFEND`, bắt buộc `p1_damage == 8'd0 && p2_damage == 8'd0`.
   - Nếu `is_flee_failed == 1'b0`, bắt buộc `p1_flee_penalty == 8'd0`.
3. **`collision_unit.v` (Va chạm Bản đồ):**
   - Nếu `is_blocked == 1'b1`, bắt buộc `(next_x, next_y) == (curr_x, curr_y)` và `is_monster == 0 && is_chest == 0 && is_gate == 0`.
   - Nếu ô đích là `TILE_MONSTER` hoặc `TILE_CHEST` nhưng đã được đánh dấu dọn (`is_cleared == 1'b1`), bắt buộc `dest_tile == TILE_PATH`.
4. **`sanity_meter_unit.v` (Tâm lý & Đói):**
   - `is_panic == (mind_level <= 8'd20)`.
   - `is_starving == (hunger_level >= 8'd90)`.
   - `atk_penalty_pct == (is_panic ? (is_hard_mode ? 7'd25 : 7'd10) : 7'd0)`.

---

## Lớp 5: Luật Bảo Toàn & Đơn Điệu (Conservation & Monotonicity)

1. **Đơn điệu Trạng thái Bản đồ (Cleared-Tile Monotonicity):**
   - Khi `rst_n == 1`, mọi bit `cleared_mask[i]` chỉ được phép chuyển từ $0 \to 1$, không bao giờ quay từ $1 \to 0$ (quái/rương đã dọn không được tự tái sinh).
2. **Bảo toàn Kho đồ (Resource Conservation):**
   - Số lượng `poppy_qty`, `marijuana_qty`, `key_qty` chỉ được tăng khi `item_receive_en == 1` và chỉ được giảm khi `item_consume_en == 1` (không tự sinh hoặc tự mất ở chu kỳ rỗi).
3. **Khóa Nhân vật Ngã gục:**
   - Nhân vật có `char_hp == 0` không thể tự hồi HP về $> 0$ nếu không có tín hiệu hồi phục hợp lệ, và không được giữ lượt `active_idx` nếu còn đồng đội có `HP > 0`.

---

## Lớp 6: Đồng Bộ Giao Tiếp & Tranh Chấp Đồng Thời (Concurrency & Timing)

1. **Trọng tài Sự kiện Đồng thời (Zero Clobbering):**
   - `inventory_ram.v`: Khi `item_consume_en == 1 && item_receive_en == 1` trên cùng 1 loại vật phẩm trong cùng 1 chu kỳ, kết quả ròng phải bằng $\text{clamp}_8(\text{qty} + \text{receive\_amount} - 1)$, không được để một nhánh ghi đè làm mất nhánh kia.
   - `sanity_meter_unit.v`: Khi `mind_restore_en == 1` xảy ra cùng chu kỳ với `step_pulse` / `encounter_pulse` / `panic_strike_pulse`, phép cộng hồi phục (kẹp trần 100) và phép trừ suy giảm phải được cộng gộp nguyên tử trong 1 chu kỳ.
2. **Khớp Chu kỳ Giữa FSM & Datapath (`battle_top.v`):**
   - Ngõ ra tổ hợp của `damage_alu` phải ổn định tại đúng chu kỳ `battle_fsm` ở `STATE_CALC` trước khi thanh ghi HP trong `inventory_ram` chốt giá trị mới.

---

## Lớp 7: Tính Sống, Khả Năng Đạt Đích & Phủ Nhánh (Liveness & `cover`)

1. **Không Kẹt Hố Đen (No Dead-End States):**
   - Từ mọi trạng thái hợp lệ đạt tới được, luôn tồn tại chuỗi tín hiệu đầu vào hữu hạn đưa được `battle_fsm` về `STATE_END`.
2. **Nhân chứng Phủ Nhánh Bắt Buộc (`cover`):**
   - Trình kiểm chứng phải tìm được ít nhất 1 vết thực thi (trace) cho mỗi kịch bản:
     - `cover` thắng trận (`STATUS_PLAYER_WIN` / `STATE_END`).
     - `cover` thua trận (`team_all_fainted == 1`).
     - `cover` đủ 3 chìa khóa (`key_qty >= 3`) và đứng tại `TILE_GATE`.
     - `cover` kích hoạt Critical Hit (`rng_bits == 4'b1111`), Head Shot, và Disarmed Enemy.
     - `cover` rơi vào trạng thái `is_panic && is_starving` đồng thời.

---

## Lớp 8: Tính Xác Định & Tương Đương Tổng Hợp (Determinism & Synthesis)

1. **Tính Xác định (Bit-Exact Determinism):**
   - Cùng trạng thái khởi tạo, cùng `seed_val`, cùng chuỗi đầu vào theo từng chu kỳ $\implies$ toàn bộ ngõ ra phải giống hệt nhau từng bit qua mọi lần chạy mô phỏng và trên phần cứng tổng hợp.
2. **Sạch Tổng hợp (Synthesis Cleanliness):**
   - Không phụ thuộc toán tử 4-trạng thái (`===`, `!==` với `x`/`z`) cho logic chức năng trong datapath 2-trạng thái (như `damage_alu.v` các dòng 44, 49, 54, 59 cần tách rõ phần fallback testbench với phần tổng hợp phần cứng).
