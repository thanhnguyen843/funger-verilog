# Formal Verification Specification (v2.0 — Solo RTL) — Funger Hardware Engine

> **Mục tiêu:** Định nghĩa các tiêu chí "lỗi" và "bất biến đúng" cho RTL solo tại `funger_terminal/src/`, làm căn cứ để SymbiYosys + Z3 kiểm chứng các harness trong `funger_terminal/formal/`.

### Phạm vi đang được chứng minh bằng máy (`formal/run_all_formal.ps1`, 8/8 PASS)

| Target | Kiểu chứng minh | Nội dung chính |
| :--- | :--- | :--- |
| `battle_fsm` | k-induction, độ sâu 20 | `b_state <= B_END_FLED`; `waiting_key` đúng 5 trạng thái chờ phím; không có strobe khi `!active`; hai tín hiệu thoát loại trừ nhau |
| `rng_unit` | k-induction, độ sâu 40 | LFSR khác 0; handshake `roll_busy`/`roll_valid`; `rand_pct <= 99`; monster ID 1..36 và khác 23 |
| `inventory_ram` | k-induction, độ sâu 20 | `hero_hp <= hero_max_hp`; `cnt_key <= 3`; cộng vật phẩm bão hòa; nạp hero đúng |
| `sanity_meter_unit` | k-induction, độ sâu 20 | Mind `<= 150`, Hunger `<= 100`; cờ panic/starving; Nas'hrah không đói |
| `tactical_stance_unit` | k-induction, độ sâu 10 | `eff_atk`, `eff_def >= 1`; phần trăm `<= 100`; regen chỉ ở Iron Guard |
| `damage_alu` | tổ hợp, toàn bộ đầu vào | Guard, Spectral, phạt flee 30%, luật Q8 cho địch mất tay |
| `collision_unit` | tổ hợp, toàn bộ đầu vào | Chặn ngoài biên, chỉ số ô, cờ ô loại trừ nhau, ô đã dọn |
| `monster_state_model` | tổ hợp, toàn bộ đầu vào | Trong suốt khớp pixel; kích thước sprite khác 0 |

Các tiêu chí bên dưới không nằm trong bảng trên được kiểm tra bằng testbench mô phỏng, lint hoặc tổng hợp Yosys, **không phải** bằng chứng minh hình thức.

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
   - Sau khi giải reset (`rst_n == 1`), harness giữ `rst_n == 1` trong mọi chu kỳ còn lại.
2. **Miền giá trị Enum hợp lệ:**
   - `limb_target` $\in \{0, 1, 2, 3, 4\}$ (`LIMB_TORSO`..`LIMB_LEGS`).
   - `p1_action`, `p2_action` $\in \{0, 1, 2, 3\}$.
   - `stance_select` $\in \{0, 1, 2, 3\}$.
   - `enemy_archetype` $\in \{0, 1, 2, 3\}$.
3. **Ràng buộc di chuyển bản đồ (`collision_unit.v`):**
   - `dir` 2-bit: mỗi lần chỉ đi 1 ô theo 1 trong 4 hướng trực giao.
   - Không cần `assume` tọa độ: mọi `curr_x`, `curr_y` đều được thử, kể cả ngoài bản đồ `36x20`.
4. **Giới hạn Mind theo nhân vật (`sanity_meter_unit.v`):**
   - `max_mind` $\in \{100, 130, 150\}$ (mặc định / Enki / Nas'hrah).

---

## Lớp 2: An Toàn Phần Cứng & Không Crash (Hardware Safety — `assert`)

1. **Zero X/Z Propagation:**
   - Sau khi `rst_n == 1`, không có thanh ghi nội hay cổng ngõ ra điều khiển nào mang giá trị bất định `X` hoặc trở kháng cao `Z`.
2. **Zero Unintended Latches:**
   - Mọi khối tổ hợp `always @(*)` (trong `battle_fsm.v`, `damage_alu.v`, `collision_unit.v`, `rng_unit.v`, `tactical_stance_unit.v`) phải gán giá trị mặc định cho tất cả biến ngõ ra trên mọi nhánh `if`/`case`.
3. **FSM An toàn & Không Deadlock (`battle_fsm.v`):**
   - `b_state` $\in [0, 20]$ (`B_MENU`..`B_END_FLED`, 21 trạng thái) tại mọi chu kỳ sau reset.
   - `waiting_key == 1` đúng tại `B_MENU`, `B_POUCH`, `B_COIN_PROMPT`, `B_COIN_SHOW`, `B_SPOILS`.
   - Khi `active == 0`, không phát strobe đánh/skill/loot và không phát tín hiệu thoát.
4. **PRNG Chống Khóa Toàn 0 (`rng_unit.v`):**
   - Sau reset `lfsr_val` không bao giờ bằng 0. Nếu bị lật bit về 0, chu kỳ burst kế tiếp nạp lại `32'hACE1_5729`.
5. **An toàn Biên Bộ Nhớ / Bit-Vector (`collision_unit.v`):**
   - Chỉ được phép truy cập `cleared_mask[target_idx]` khi đồng thời thỏa `0 <= target_x < 36` và `0 <= target_y < 20` (cấm aliasing chỉ số hàng khi `target_x < 0` hoặc `target_x >= 36`).

---

## Lớp 3: Chính Xác Số Học & Bão Hòa (Arithmetic & Range Bounds — `assert`)

1. **Phép cộng bão hòa 8-bit ($\text{sat\_add}_8$):**
   - Mọi phép cộng bão hòa phải được tính trên $\ge 9\text{ bit}$ (`{1'b0, a} + {1'b0, b}`) trước khi so sánh với `9'd255`, bảo đảm kết quả luôn bằng $\min(255, a + b)$, tuyệt đối không quay vòng $\pmod{256}$.
2. **Phép trừ bão hòa 8-bit ($\text{sat\_sub}_8$):**
   - Kết quả luôn bằng $\max(0, a - b)$, tuyệt đối không underflow từ `0` vòng lên `255`.
3. **Miền giá trị ngõ ra hợp lệ:**
   - `rng_unit.v`: $0 \le \text{rand\_pct} \le 99$; $1 \le \text{rand\_monster\_id} \le 36$ và $\text{rand\_monster\_id} \ne 23$.
   - `sanity_meter_unit.v`: $0 \le \text{mind\_level} \le \text{max\_mind} \le 150$; $0 \le \text{hunger\_level} \le 100$.
   - `tactical_stance_unit.v`: $\text{eff\_atk} \ge 1$ và $\text{eff\_def} \ge 1$ ở mọi stance.
   - `damage_alu.v`: Phép nhân `p1_curr_hp * 77` không tràn trước khi dịch phải `>> 8`.

---

## Lớp 4: Bất Biến Hành Vi Theo Kế Hoạch (Behavioral Invariants — `assert`)

1. **`inventory_ram.v` (Hero solo & Kho đồ):**
   - `hero_hp <= hero_max_hp` và `cnt_key <= 3`.
   - Khi `load_en == 1`, ở chu kỳ kế tiếp `hero_id == load_hero_id`, `hero_hp == hero_max_hp == load_max_hp`, `cnt_key == 0`.
2. **`damage_alu.v` (Logic Giao tranh):**
   - Nếu `enemy_archetype == ARCHETYPE_SPECTRAL`, `raw_dmg_1to2 == 8'd0`.
   - Nếu `enemy_archetype == ARCHETYPE_ARMORED`, `raw_dmg_1to2 == 8'd2`.
   - Nếu cả hai cùng `ACTION_DEFEND` và địch còn tay (`!enemy_disarmed`), bắt buộc `p1_damage == 8'd0 && p2_damage == 8'd0`.
   - **Q8 (a):** địch mất tay không thể thủ: `p2_action == ACTION_DEFEND` cho kết quả giống hệt `ACTION_ATTACK`.
   - **Q8 (b):** hero GUARD không cộng dồn lên địch mất tay: `p1_damage == max(2, ATK >> 2)` (ngoài chế độ lethal).
   - Nếu `is_flee_failed == 1'b0`, bắt buộc `p1_flee_penalty == 8'd0`.
3. **`collision_unit.v` (Va chạm Bản đồ):**
   - Nếu `is_blocked == 1'b1`, bắt buộc `(next_x, next_y) == (curr_x, curr_y)` và `is_monster == 0 && is_chest == 0 && is_gate == 0`.
   - Nếu ô đích là `TILE_MONSTER` hoặc `TILE_CHEST` nhưng đã được đánh dấu dọn (`is_cleared == 1'b1`), bắt buộc `dest_tile == TILE_PATH`.
4. **`sanity_meter_unit.v` (Tâm lý & Đói):**
   - `is_panic == (mind_level <= 8'd20)`.
   - `is_starving == (hunger_level >= 8'd90)`.
   - `starve_tick` chỉ bật khi `step_pulse == 1` và `no_hunger == 0`.
   - Phạt panic (-25% sát thương của hero) nằm ở `combat_resolver.v`, kiểm bằng `tb_combat_resolver.v`.

---

## Lớp 5: Luật Bảo Toàn & Đơn Điệu (Conservation & Monotonicity)

1. **Đơn điệu Trạng thái Bản đồ (Cleared-Tile Monotonicity):**
   - Khi `rst_n == 1`, mọi bit `cleared_mask[i]` chỉ được phép chuyển từ $0 \to 1$, không bao giờ quay từ $1 \to 0$ (quái/rương đã dọn không được tự tái sinh).
2. **Bảo toàn Kho đồ (Resource Conservation):**
   - Số lượng `cnt_*` chỉ được tăng khi `item_receive_en == 1` và chỉ được giảm khi `item_consume_en == 1` (không tự sinh hoặc tự mất ở chu kỳ rỗi).
3. **Khóa Hero Ngã gục:**
   - `hero_hp == 0` chỉ tăng trở lại khi có `hp_we` (Totem of Undying) hoặc `load_en` (ván mới); không có Totem thì `GS_GAME_OVER`.

---

## Lớp 6: Đồng Bộ Giao Tiếp & Tranh Chấp Đồng Thời (Concurrency & Timing)

1. **Trọng tài Sự kiện Đồng thời (Zero Clobbering):**
   - `inventory_ram.v`: Khi `item_consume_en == 1 && item_receive_en == 1` trên cùng 1 loại vật phẩm trong cùng 1 chu kỳ, kết quả ròng phải bằng $\text{clamp}_8(\text{qty} + \text{receive\_amount} - 1)$, không được để một nhánh ghi đè làm mất nhánh kia.
   - `sanity_meter_unit.v`: Khi `mind_add_en` và `mind_sub_en` cùng bật, RTL trừ trước (sàn 0) rồi cộng (trần `max_mind`) trong cùng 1 chu kỳ. Hunger: cộng bước đi, trừ, rồi cộng (trần 100).
2. **Khớp Chu kỳ Giữa FSM & Datapath (`battle_top.v`):**
   - Ngõ ra tổ hợp của `damage_alu` và `combat_resolver` phải ổn định trong chu kỳ `B_HIT_APPLY` / `B_STRIKE` trước khi `enemy_unit` / `inventory_ram` chốt HP mới.

---

## Lớp 7: Tính Sống, Khả Năng Đạt Đích & Phủ Nhánh (Liveness & `cover`)

1. **Không Kẹt Hố Đen (No Dead-End States):**
   - Từ mọi trạng thái hợp lệ đạt tới được, luôn tồn tại chuỗi tín hiệu đầu vào hữu hạn kết thúc trận (`exit_to_map` hoặc `exit_to_game_over`).
2. **Nhân chứng Phủ Nhánh Bắt Buộc (`cover`):**
   - Trình kiểm chứng phải tìm được ít nhất 1 vết thực thi (trace) cho mỗi kịch bản:
     - `cover` thắng trận (`B_SPOILS`), bỏ chạy (`B_END_FLED`), thua trận (`exit_to_game_over`).
     - `cover` đủ 3 chìa khóa (`cnt_key == 3`) và `hero_hp == 0`.
     - `cover` Critical Hit (`rng_bits == 4'b1111`) vào đầu, và GUARD trước địch mất tay.
     - `cover` từng trạng thái `is_panic`, `is_starving`, `starve_tick`.

---

## Lớp 8: Tính Xác Định & Tương Đương Tổng Hợp (Determinism & Synthesis)

1. **Tính Xác định (Bit-Exact Determinism):**
   - Cùng trạng thái khởi tạo, cùng `seed_val`, cùng chuỗi đầu vào theo từng chu kỳ $\implies$ toàn bộ ngõ ra phải giống hệt nhau từng bit qua mọi lần chạy mô phỏng và trên phần cứng tổng hợp.
2. **Sạch Tổng hợp (Synthesis Cleanliness):**
   - Không phụ thuộc toán tử 4-trạng thái (`===`, `!==` với `x`/`z`) cho logic chức năng trong datapath 2-trạng thái (`damage_alu.v` hiện không còn kiểm tra X/Z).
