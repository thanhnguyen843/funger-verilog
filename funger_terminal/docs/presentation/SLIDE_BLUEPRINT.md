# Slide Blueprint (v1.0) — Funger Hardware Engine + Formal Verification

> **Engine:** `Hybrid ZUI` (`17-hybrid-zui-master-template.html` — kết hợp Flat Slides `1920×1080` + ZUI Spatial Canvas `3600×2200`)  
> **Theme:** `T12 Hybrid ZUI` (Neo-Brutalism Monochrome `#FFFFFF` / `#F4F4F4` / `#0A0A0A`, viền `3px`, `Space Grotesk` + `JetBrains Mono`, kết hợp `.slide.dark` tạo nhịp thở)

---

## 1. Kiến Trúc Tổng Thể (Flat Slides + ZUI Execution Trace)

### Phần A — Mở Đầu (Flat Slides `1920×1080`)
| # | Tiêu đề khẳng định | Layout | Nội dung & Đồ họa |
| :---: | :--- | :--- | :--- |
| **01** | **Funger Hardware Engine & Formal Verification** | `#01 Editorial Cover` | Bỏ ảnh JPEG; dùng **đồ họa vuông / pixel-art retro SVG thuần** (khối CRT/chip + tag `PURE VERILOG RTL`) |
| **02** | **Lộ trình 4 chặng: Từ RTL đến Chứng minh Hình thức** | `#27 Agenda Overview` | Lưới 2×2: (1) Kiến trúc L0, (2) Execution Trace L1→L2, (3) 2 Lỗi thực tế, (4) Kết quả SBY + Z3 |

### Phần B — Bản Đồ Kiến Trúc & Execution Trace (ZUI Canvas `3600×2200` — 1 Nút Tiến `→`)
> **Khắc phục lỗi khó nhìn trên máy chiếu:**
> - **Mức L0 (`scale < 0.58`):** Chỉ hiện **4 khối lớn** (`01 BATTLE FSM`, `02 ENTROPY CORE`, `03 DAMAGE ALU`, `04 INVENTORY RAM`) + **4 bus chính**, chữ to `32–38px`, **không hiện chữ nhỏ**.
> - **Mức L1 (`0.58 <= scale < 1.35`):** Khối L0 morph/bung 3–4 sub-module bên trong; các khối không liên quan tự mờ (`opacity: 0.15`).
> - **Mức L2 (`scale >= 1.35`):** Hiện khung **Code Spotlight (`S03`-style 2D)** gồm 10–12 dòng Verilog thật + **thanh highlight `.code-hl-bar` trượt mượt** theo từng bước chạy + ô **L3 Live State** (hiển thị giá trị thanh ghi ngay cạnh code).

**Tuyến chạy tuyến tính 15 bước (`→` / `Space` đi tới hết):**
1. **L0 Overview:** Toàn cảnh 4 khối + 4 bus chính.
2. **L1 `CTRL` (`battle_fsm.v`) → L2 Code (`S03`):** Highlight dòng 04–05 (`STATE_INPUT → STATE_CALC`).
3. **L0→L1 `RNG` (`rng_unit.v`) → L2 Code (`S03`):** Highlight dòng 06–07 (SEU Guard `== 32'd0`) → dòng 08–10 (`rng_bits = 4'b1111` Crit 6.25%).
4. **L1 `ALU` (`damage_alu.v`) → L2 Code (`S03`):** Trace 1 lượt đánh (`ATK=30, DEF=16, LIMB_HEAD`):
   - Dòng 02–03: `raw = 30 - 8 = 22`
   - Dòng 05–06: `LIMB_HEAD` → `22 + 11 = 33`
   - Dòng 10–11: `Crit 1.5x` → `33 + 16 = 49` (`eff_dmg_1to2 = 8'd49`).
5. **L1 `MEM` (`inventory_ram.v`) → L2 Code (`S03`):** Highlight dòng 02–08 (9-bit Unified Consume + Receive, chống tràn & chống ghi đè).
6. **L0→L2 Quay lại `CTRL`:** Highlight dòng 06–07 (`STATE_RENDER → STATE_CHECK`) → Zoom out về L0 tổng kết 1 chu kỳ.

### Phần C — Phân Tích Lỗi & Kết Quả Kiểm Chứng (Flat Slides `1920×1080`)
| # | Tiêu đề khẳng định | Layout | Nội dung & Dữ liệu thật |
| :---: | :--- | :--- | :--- |
| **05** | **Vì sao 7/7 cổng Fuzzing vẫn có thể bỏ sót lỗi góc?** | `#04 Chapter Divider` (`.dark`) | Nhịp nghỉ đảo cực nền tối, chuyển sang phần Formal Verification |
| **06** | **Lỗi #1 (`inventory_ram.v`): Tràn số 8-bit `>255` quay vòng mod 256** | `S04 Code Diff / Refactor` | So sánh `- BEFORE` (cộng 8-bit bị tràn) vs `+ AFTER` (`{1'b0, ...} > 9'd255`) |
| **07** | **Lỗi #2 (`rng_unit.v`): Async reset nạp `seed_val` động lỗi tổng hợp** | `#23 Before & After` | So sánh cấu trúc RTL: `negedge rst_n` động → Sync reset `always @(posedge clk)` |
| **08** | **8/8 module đạt Formal Verification (`prove` + `cover`) trong ~25 giây** | `#07 Big Number` (`.dark`) | Hero: `8/8` (`~25s` SBY + Z3); phụ: `27/27` Yosys Lint Clean, `7/7` Sim Gates PASS |
| **09** | **Tiêu chuẩn 8 lớp L1–L8 bảo chứng từ đầu vào đến tổng hợp** | `P06 Audit Checklist` | Liệt kê 8 lớp `L1..L8` (`assume`, `assert`, `cover`, `equiv`) + trạng thái `PASS` |
| **10** | **Ba nguyên tắc cốt lõi khi xây dựng Hardware Engine** | `#28 Key Takeaways` | 3 đúc kết: (1) Tách L0/L1, (2) Fuzzing + Formal song hành, (3) Sạch tổng hợp từ đầu |

---

## 2. Kiểm Tra 5 Guardrails (`[G1]`–`[G5]`)
- **`[G1]` Không lặp layout liên tiếp:** `#01 → #27 → Z01 (L0..L2/S03) → #04 → S04 → #23 → #07 → P06 → #28` — **ĐẠT**.
- **`[G2]` Trần mật độ:** L0 chỉ 4 khối, không nhồi 28 file; L2 mỗi khung code 10–12 dòng — **ĐẠT**.
- **`[G3]` Nhịp thở thị giác:** Có 2 slide `.dark` (`#04` và `#07`) xen giữa các cụm kỹ thuật — **ĐẠT**.
- **`[G4]` Trung thực dữ liệu:** 100% số liệu & trích đoạn Verilog lấy trực tiếp từ repo `funger_terminal` — **ĐẠT**.
- **`[G5]` An toàn Morph & Print:** ZUI dùng `getWorldRect` + `frameRect` chống sai lệch zoom, và `@media print` mở toàn bộ `STOPS` — **ĐẠT**.
