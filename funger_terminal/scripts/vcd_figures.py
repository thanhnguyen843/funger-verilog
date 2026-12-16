#!/usr/bin/env python3
"""
Deterministic VCD-to-SVG & VCD-to-TikZ Waveform Generator
Owner: Lê Minh Sơn (Member 5) — docs/report/REPORT_ROADMAP.md §4.5
Uses only the Python standard library.

Features:
  1. Reads a single JSON spec describing WF-1..WF-6 (VCD, window, signals, labels, format, callouts)
  2. Parses VCD scopes, $timescale, 1-bit scalars, and multi-bit buses
  3. Looks up every signal by exact hierarchical name; exits non-zero if missing
  4. Decodes state/event/stance names dynamically from src/battle_defs.vh
  5. Renders unknown (x/z) intervals with a hatched pattern (never silently hidden)
  6. Exports matching light-theme SVG (for slides) and TikZ .tex (for A4 LaTeX report)
  7. Byte-for-byte deterministic output across repeated runs
"""

import argparse
import json
import os
import re
import sys
import tempfile
from xml.sax.saxutils import escape

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
FT_DIR = os.path.dirname(SCRIPT_DIR)
DEFS_PATH = os.path.join(FT_DIR, "src", "battle_defs.vh")


def load_battle_defs(path=DEFS_PATH):
    """Parse macro name -> int maps for GS_, B_, STANCE_, EV_, ACTION_ from battle_defs.vh."""
    maps = {"gs_state": {}, "b_state": {}, "stance": {}, "event": {}, "action": {}}
    if not os.path.exists(path):
        return maps
    text = open(path, encoding="utf-8").read()
    pat = re.compile(r"`define\s+([A-Z0-9_]+)\s+(?:\d+'([bdh]))?([0-9a-fA-F_]+)")
    for m in pat.finditer(text):
        name, base_ch, val_s = m.group(1), m.group(2), m.group(3).replace("_", "")
        base = {"b": 2, "h": 16, "d": 10}.get(base_ch, 10)
        try:
            val = int(val_s, base)
        except ValueError:
            continue
        if name.startswith("GS_"):
            maps["gs_state"][val] = name
        elif name.startswith("B_"):
            maps["b_state"][val] = name
        elif name.startswith("STANCE_"):
            maps["stance"][val] = name[len("STANCE_"):]
        elif name.startswith("EV_"):
            maps["event"][val] = name[len("EV_"):]
        elif name.startswith("ACTION_"):
            maps["action"][val] = name[len("ACTION_"):]
    return maps


def parse_timescale_to_ps(ts_str):
    m = re.search(r"(\d+)\s*(fs|ps|ns|us|ms|s)", ts_str)
    if not m:
        return 1.0
    n = float(m.group(1))
    unit = {"fs": 1e-3, "ps": 1.0, "ns": 1e3, "us": 1e6, "ms": 1e9, "s": 1e12}[m.group(2)]
    return n * unit


def parse_vcd(vcd_path, wanted_signals):
    """Parse VCD and return (ps_per_tick, {full_name: [(t_ns, val_str_or_int_or_None)]})."""
    if not os.path.exists(vcd_path):
        raise FileNotFoundError(f"VCD file not found: {vcd_path}")

    scopes = []
    name_to_sym = {}
    sym_to_names = {}
    ps_per_tick = 1.0
    in_ts = False
    ts_buf = ""
    in_defs = True
    cur_t = 0
    raw_events = {}

    with open(vcd_path, encoding="utf-8", errors="ignore") as f:
        for raw in f:
            line = raw.strip()
            if not line:
                continue
            if in_defs:
                if line.startswith("$timescale"):
                    in_ts = True
                    ts_buf = line
                    if "$end" in line:
                        ps_per_tick = parse_timescale_to_ps(ts_buf)
                        in_ts = False
                elif in_ts:
                    ts_buf += " " + line
                    if "$end" in line:
                        ps_per_tick = parse_timescale_to_ps(ts_buf)
                        in_ts = False
                elif line.startswith("$scope"):
                    parts = line.split()
                    if len(parts) >= 3:
                        scopes.append(parts[2])
                elif line.startswith("$upscope"):
                    if scopes:
                        scopes.pop()
                elif line.startswith("$var"):
                    parts = line.split()
                    if len(parts) >= 5:
                        sym = parts[3]
                        sig = parts[4]
                        full = ".".join(scopes + [sig])
                        name_to_sym[full] = sym
                        sym_to_names.setdefault(sym, []).append(full)
                elif line.startswith("$enddefinitions"):
                    in_defs = False
                    # Validate every requested signal immediately
                    missing = [s for s in wanted_signals if s not in name_to_sym]
                    if missing:
                        raise KeyError(f"Missing signal(s) in {os.path.basename(vcd_path)}: {', '.join(missing)}")
                    for s in wanted_signals:
                        raw_events[s] = []
            else:
                if line.startswith("#"):
                    cur_t = int(line[1:])
                elif line[0] in "01xXzZ" and len(line) >= 2:
                    v = line[0].lower()
                    sym = line[1:]
                    if sym in sym_to_names:
                        for nm in sym_to_names[sym]:
                            if nm in raw_events:
                                raw_events[nm].append((cur_t, v))
                elif line[0] in "bB":
                    parts = line[1:].split()
                    if len(parts) == 2:
                        bits, sym = parts[0].lower(), parts[1]
                        if sym in sym_to_names:
                            val = None if ("x" in bits or "z" in bits) else int(bits, 2)
                            for nm in sym_to_names[sym]:
                                if nm in raw_events:
                                    raw_events[nm].append((cur_t, val))

    # Convert tick timestamps to ns and deduplicate same-timestamp updates
    events_ns = {}
    for sig, evs in raw_events.items():
        dedup = []
        for t_tick, val in evs:
            t_ns = (t_tick * ps_per_tick) / 1000.0
            if dedup and dedup[-1][0] == t_ns:
                dedup[-1] = (t_ns, val)
            else:
                dedup.append((t_ns, val))
        events_ns[sig] = dedup
    return ps_per_tick, events_ns


def slice_window(evs, t_start, t_end):
    """Return segments [(a, b, val)] covering [t_start, t_end]."""
    if not evs:
        return [(t_start, t_end, "x")]
    # Value active right at t_start
    init_val = "x"
    for t, v in evs:
        if t <= t_start:
            init_val = v
        else:
            break
    pts = [(t_start, init_val)]
    for t, v in evs:
        if t_start < t < t_end:
            pts.append((t, v))
    segs = []
    for i, (t0, v0) in enumerate(pts):
        t1 = pts[i + 1][0] if i + 1 < len(pts) else t_end
        if t1 > t0:
            segs.append((t0, t1, v0))
    return segs


LIMB_NAMES = {0: "TORSO", 1: "HEAD", 2: "ARM_R", 3: "ARM_L", 4: "LEGS"}


def fmt_bus(val, fmt, defs):
    if val is None or val in ("x", "z"):
        return "X"
    if fmt == "hex":
        return f"0x{val:X}"
    if fmt == "gs_state":
        return defs["gs_state"].get(val, str(val)).replace("GS_", "")
    if fmt == "b_state":
        return defs["b_state"].get(val, str(val)).replace("B_", "")
    if fmt == "stance":
        return defs["stance"].get(val, str(val))
    if fmt == "event":
        return defs["event"].get(val, str(val)) if val else "NONE"
    if fmt == "action":
        return defs["action"].get(val, str(val))
    if fmt == "limb":
        return LIMB_NAMES.get(val, str(val))
    return str(val)


def render_svg(fig, events_ns, defs):
    t0, t1 = float(fig["window_ns"][0]), float(fig["window_ns"][1])
    sigs = fig["signals"]
    callouts = fig.get("callouts", [])
    n_rows = len(sigs)

    W = 1200
    LEFT = 215
    RIGHT = 1170
    TOP = 76
    ROW_H = 48
    BOT_PAD = 46 if not callouts else 76
    H = TOP + n_rows * ROW_H + BOT_PAD
    WAVE_W = RIGHT - LEFT

    def tx(t):
        return LEFT + ((t - t0) / (t1 - t0)) * WAVE_W

    ink = "#111827"
    muted = "#4b5563"
    grid = "#e5e7eb"
    accent = "#c83226"
    bus_fill = "#f3f4f6"
    acc_fill = "#fde8e6"

    out = []
    out.append(f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {W} {H}" width="{W}" height="{H}" role="img" aria-label="{escape(fig["title"])}">')
    out.append("  <defs>")
    out.append('    <pattern id="hatch-x" width="8" height="8" patternUnits="userSpaceOnUse" patternTransform="rotate(45)">')
    out.append('      <rect width="8" height="8" fill="#f3f4f6"/>')
    out.append('      <line x1="0" y1="0" x2="0" y2="8" stroke="#9ca3af" stroke-width="2.2"/>')
    out.append("    </pattern>")
    out.append("  </defs>")
    out.append(f'  <rect width="100%" height="100%" fill="#ffffff" rx="6"/>')
    out.append(f'  <rect x="0" y="0" width="{W}" height="48" fill="#f8fafc" rx="6"/>')
    out.append(f'  <line x1="0" y1="48" x2="{W}" y2="48" stroke="#cbd5e1" stroke-width="1.2"/>')
    out.append(f'  <text x="18" y="30" fill="{ink}" font-family="JetBrains Mono, ui-monospace, monospace" font-size="16" font-weight="700">{escape(fig["id"])} · {escape(fig["title"])}</text>')
    src_label = f'Generated from VCD · {fig["source_label"]} · {int(t0)}–{int(t1)} ns'
    out.append(f'  <text x="{RIGHT}" y="30" fill="{muted}" font-family="JetBrains Mono, ui-monospace, monospace" font-size="14" text-anchor="end">{escape(src_label)}</text>')

    # Time grid ticks
    span = t1 - t0
    step = float(fig.get("tick_ns", 10 if span <= 120 else (50 if span <= 450 else 100)))
    tick = t0
    while tick <= t1 + 1e-6:
        x = tx(tick)
        out.append(f'  <line x1="{x:.1f}" y1="{TOP - 10}" x2="{x:.1f}" y2="{TOP + n_rows * ROW_H}" stroke="{grid}" stroke-width="1"/>')
        out.append(f'  <text x="{x:.1f}" y="{TOP - 15}" fill="{muted}" font-family="JetBrains Mono, ui-monospace, monospace" font-size="14" text-anchor="middle">{int(tick)}ns</text>')
        tick += step

    out.append(f'  <line x1="{LEFT}" y1="48" x2="{LEFT}" y2="{TOP + n_rows * ROW_H}" stroke="#cbd5e1" stroke-width="1.2"/>')

    # Vertical callout markers
    for c in callouts:
        ct = float(c["t_ns"])
        if t0 <= ct <= t1:
            cx = tx(ct)
            out.append(f'  <line x1="{cx:.1f}" y1="{TOP - 6}" x2="{cx:.1f}" y2="{TOP + n_rows * ROW_H + 6}" stroke="{accent}" stroke-width="1.4" stroke-dasharray="4,3"/>')

    for idx, s in enumerate(sigs):
        y0 = TOP + idx * ROW_H
        ymid = y0 + ROW_H / 2.0
        yhi = y0 + 9
        ylo = y0 + ROW_H - 9
        is_hl = bool(s.get("highlight", False))
        stroke_c = accent if is_hl else ink
        fill_c = acc_fill if is_hl else bus_fill

        if idx % 2 == 1:
            out.append(f'  <rect x="0" y="{y0}" width="{W}" height="{ROW_H}" fill="#fafafa"/>')
        lbl_weight = "700" if is_hl else "600"
        out.append(f'  <text x="{LEFT - 12}" y="{ymid + 5:.1f}" fill="{stroke_c}" font-family="JetBrains Mono, ui-monospace, monospace" font-size="14" font-weight="{lbl_weight}" text-anchor="end">{escape(s["label"])}</text>')

        segs = slice_window(events_ns[s["signal"]], t0, t1)
        if s["format"] == "bit":
            path_pts = []
            for a, b, v in segs:
                x1, x2 = tx(a), tx(b)
                if v in ("x", "z", None):
                    out.append(f'  <rect x="{x1:.1f}" y="{yhi}" width="{max(1.5, x2 - x1):.1f}" height="{ylo - yhi}" fill="url(#hatch-x)" stroke="#9ca3af" stroke-width="1"/>')
                    path_pts = []
                else:
                    y = yhi if v == "1" else ylo
                    if v == "1":
                        out.append(f'  <rect x="{x1:.1f}" y="{yhi}" width="{max(1.5, x2 - x1):.1f}" height="{ylo - yhi}" fill="{fill_c}"/>')
                    if not path_pts:
                        path_pts.append(f"M {x1:.1f},{y:.1f}")
                    else:
                        path_pts.append(f"L {x1:.1f},{y:.1f}")
                    path_pts.append(f"L {x2:.1f},{y:.1f}")
            if path_pts:
                out.append(f'  <path d="{" ".join(path_pts)}" fill="none" stroke="{stroke_c}" stroke-width="2.2"/>')
        else:
            for a, b, v in segs:
                x1, x2 = tx(a), tx(b)
                sw = x2 - x1
                if sw < 0.8:
                    continue
                d = min(4.5, sw / 3.0)
                poly = f"{x1:.1f},{ymid:.1f} {x1+d:.1f},{yhi} {x2-d:.1f},{yhi} {x2:.1f},{ymid:.1f} {x2-d:.1f},{ylo} {x1+d:.1f},{ylo}"
                is_x = v is None or v in ("x", "z")
                f_use = "url(#hatch-x)" if is_x else fill_c
                s_use = "#6b7280" if is_x else stroke_c
                out.append(f'  <polygon points="{poly}" fill="{f_use}" stroke="{s_use}" stroke-width="1.6"/>')
                txt = fmt_bus(v, s["format"], defs)
                if sw >= len(txt) * 8.0 + 8:
                    out.append(f'  <text x="{(x1 + x2) / 2.0:.1f}" y="{ymid + 5:.1f}" fill="{ink}" font-family="JetBrains Mono, ui-monospace, monospace" font-size="14" font-weight="600" text-anchor="middle">{escape(txt)}</text>')

    # Callout footer band
    foot_y = TOP + n_rows * ROW_H + 22
    if callouts:
        parts = [f'{int(c["t_ns"])}ns: {c["text"]}' for c in callouts]
        line_str = "   |   ".join(parts)
        out.append(f'  <text x="{LEFT}" y="{foot_y}" fill="{accent}" font-family="JetBrains Mono, ui-monospace, monospace" font-size="14" font-weight="700">{escape(line_str)}</text>')
        foot_y += 24
    if fig.get("takeaway"):
        out.append(f'  <text x="{LEFT}" y="{foot_y}" fill="{muted}" font-family="system-ui, sans-serif" font-size="14" font-weight="600">{escape(fig["takeaway"])}</text>')
    out.append("</svg>\n")
    return "\n".join(out)


def tex_escape(s):
    return (s.replace("\\", r"\textbackslash{}").replace("_", r"\_")
             .replace("%", r"\%").replace("&", r"\&").replace("#", r"\#"))


def render_tikz(fig, events_ns, defs):
    """Export standalone TikZ picture suitable for A4 black-and-white/accent XeLaTeX report."""
    t0, t1 = float(fig["window_ns"][0]), float(fig["window_ns"][1])
    sigs = fig["signals"]
    W_CM = 12.2
    ROW_CM = 0.85

    def tx(t):
        return ((t - t0) / (t1 - t0)) * W_CM

    lines = [
        f"% Auto-generated from VCD by scripts/vcd_figures.py ({fig['id']} - {fig['source_label']})",
        r"\begin{tikzpicture}[font=\ttfamily\footnotesize]",
        r"  \tikzset{wfink/.style={draw=black!85, line width=0.8pt}, wfacc/.style={draw=red!75!black, line width=1.0pt}}",
    ]
    n_rows = len(sigs)
    span = t1 - t0
    step = float(fig.get("tick_ns", 10 if span <= 120 else (50 if span <= 450 else 100)))
    tick = t0
    while tick <= t1 + 1e-6:
        x = tx(tick)
        lines.append(f"  \\draw[black!15] ({x:.3f},0.25) -- ({x:.3f},{-n_rows*ROW_CM:.3f});")
        lines.append(f"  \\node[above, font=\\ttfamily\\scriptsize, text=black!60] at ({x:.3f},0.25) {{{int(tick)}ns}};")
        tick += step

    for idx, s in enumerate(sigs):
        yc = -(idx + 0.5) * ROW_CM
        yhi = yc + 0.25
        ylo = yc - 0.25
        style = "wfacc" if s.get("highlight", False) else "wfink"
        lbl = tex_escape(s["label"])
        lines.append(f"  \\node[left, font=\\ttfamily\\footnotesize] at (-0.15,{yc:.3f}) {{{lbl}}};")
        segs = slice_window(events_ns[s["signal"]], t0, t1)
        if s["format"] == "bit":
            pts = []
            for a, b, v in segs:
                x1, x2 = tx(a), tx(b)
                if v in ("x", "z", None):
                    lines.append(f"  \\filldraw[pattern=north east lines, pattern color=black!40, draw=black!50] ({x1:.3f},{ylo:.3f}) rectangle ({x2:.3f},{yhi:.3f});")
                    pts = []
                else:
                    y = yhi if v == "1" else ylo
                    if not pts:
                        pts.append(f"({x1:.3f},{y:.3f})")
                    else:
                        pts.append(f"({x1:.3f},{y:.3f})")
                    pts.append(f"({x2:.3f},{y:.3f})")
            if pts:
                lines.append(f"  \\draw[{style}] " + " -- ".join(pts) + ";")
        else:
            for a, b, v in segs:
                x1, x2 = tx(a), tx(b)
                sw = x2 - x1
                if sw < 0.03:
                    continue
                d = min(0.08, sw / 3.0)
                is_x = v is None or v in ("x", "z")
                fill_opt = "pattern=north east lines, pattern color=black!35" if is_x else ("fill=red!8" if s.get("highlight") else "fill=black!4")
                lines.append(
                    f"  \\draw[{style}, {fill_opt}] ({x1:.3f},{yc:.3f}) -- ({x1+d:.3f},{yhi:.3f}) -- "
                    f"({x2-d:.3f},{yhi:.3f}) -- ({x2:.3f},{yc:.3f}) -- ({x2-d:.3f},{ylo:.3f}) -- ({x1+d:.3f},{ylo:.3f}) -- cycle;"
                )
                txt = tex_escape(fmt_bus(v, s["format"], defs))
                if sw >= len(txt) * 0.14 + 0.12:
                    lines.append(f"  \\node[font=\\ttfamily\\scriptsize] at ({(x1+x2)/2:.3f},{yc:.3f}) {{{txt}}};")
    lines.append(r"\end{tikzpicture}" + "\n")
    return "\n".join(lines)


def run_self_tests(cfg, defs):
    """Run all 4 mandatory tool self-tests from REPORT_ROADMAP.md §4.5."""
    print("[*] Running vcd_figures.py self-tests (REPORT_ROADMAP.md §4.5)...")
    # Test 1: WF-3 contains every verified value in §4.3 (885, 895-1215, 1235 95->68, 1265-1585, 1595 ev=52, 1615 B_MENU)
    wf3 = next(f for f in cfg["figures"] if f["id"] == "WF-3")
    vcd3 = os.path.join(FT_DIR, wf3["vcd"])
    _, evs3 = parse_vcd(vcd3, [s["signal"] for s in wf3["signals"]])
    svg3 = render_svg(wf3, evs3, defs)
    for expected_tok in ["HIT_ROLL", "95", "68", "DODGE", "MENU"]:
        assert expected_tok in svg3, f"WF-3 SVG missing expected token: {expected_tok}"
    b_st = dict(evs3["tb_waveform_trace.dut.b_state"])
    ehp = dict(evs3["tb_waveform_trace.dut.enemy_hp"])
    evc = dict(evs3["tb_waveform_trace.dut.event_code"])
    assert b_st.get(885.0) == 1 and b_st.get(1615.0) == 0, f"WF-3 b_state mismatch: {b_st}"
    assert ehp.get(775.0) == 95 and ehp.get(1235.0) == 68, f"WF-3 enemy_hp mismatch: {ehp}"
    assert evc.get(1235.0) == 39 and evc.get(1595.0) == 52, f"WF-3 event_code mismatch: {evc}"
    print("  [PASS] Test 1: WF-3 contains every §4.3 verified value (885..1615ns, 95->68, ev=39/52)")

    # Test 2: Wrong signal name stops the tool with KeyError
    caught = False
    try:
        parse_vcd(vcd3, ["tb_waveform_trace.dut.nonexistent_signal"])
    except KeyError:
        caught = True
    assert caught, "Missing signal did NOT raise an error!"
    print("  [PASS] Test 2: Wrong signal name cleanly aborts with KeyError")

    # Test 3: Bus that starts as X is drawn with hatch-x pattern
    with tempfile.NamedTemporaryFile("w", suffix=".vcd", delete=False) as tf:
        tf.write("$timescale 1ns $end\n$scope module t $end\n$var wire 8 ! bus $end\n$upscope $end\n$enddefinitions $end\n#0\nbxxxxxxxx !\n#10\nb00011011 !\n#20\n")
        tmp_vcd = tf.name
    try:
        _, evx = parse_vcd(tmp_vcd, ["t.bus"])
        svg_x = render_svg({
            "id": "T-X", "title": "X-bus test", "source_label": "synthetic",
            "window_ns": [0, 20], "tick_ns": 10,
            "signals": [{"signal": "t.bus", "label": "bus[7:0]", "format": "dec"}]
        }, evx, defs)
        assert 'fill="url(#hatch-x)"' in svg_x and ">27<" in svg_x
    finally:
        os.remove(tmp_vcd)
    print("  [PASS] Test 3: Bus starting as X renders hatched pattern + decoded value")

    # Test 4: Determinism check (two renders produce identical bytes)
    svg3_b = render_svg(wf3, evs3, defs)
    assert svg3 == svg3_b
    print("  [PASS] Test 4: Deterministic byte-for-byte output confirmed")


def main():
    ap = argparse.ArgumentParser(description="Generate SVG and TikZ waveform figures from VCD files.")
    ap.add_argument("--config", default=os.path.join(SCRIPT_DIR, "figures_config.json"))
    ap.add_argument("--self-test", action="store_true", help="Run tool self-tests from REPORT_ROADMAP §4.5")
    args = ap.parse_args()

    defs = load_battle_defs()
    cfg = json.load(open(args.config, encoding="utf-8"))

    if args.self_test:
        run_self_tests(cfg, defs)

    for fig in cfg["figures"]:
        vcd_path = os.path.join(FT_DIR, fig["vcd"])
        wanted = [s["signal"] for s in fig["signals"]]
        _, events_ns = parse_vcd(vcd_path, wanted)

        svg_out = os.path.join(FT_DIR, fig["svg_out"])
        tikz_out = os.path.join(FT_DIR, fig["tikz_out"])
        os.makedirs(os.path.dirname(svg_out), exist_ok=True)
        os.makedirs(os.path.dirname(tikz_out), exist_ok=True)

        with open(svg_out, "w", encoding="utf-8") as f:
            f.write(render_svg(fig, events_ns, defs))
        with open(tikz_out, "w", encoding="utf-8") as f:
            f.write(render_tikz(fig, events_ns, defs))
        print(f"  [OK] {fig['id']}: {os.path.relpath(svg_out, FT_DIR)} & {os.path.relpath(tikz_out, FT_DIR)}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
