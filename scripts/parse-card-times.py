#!/usr/bin/env python3
"""
Parse Vodka Legacy last.log for LARP_CARD_TIMES GPU profiling & health checks.

Usage:
  ./parse-card-times.py [path/to/last.log] [--top=15] [--last]
"""

import argparse
import re
import sys
from collections import defaultdict
from pathlib import Path

DEFAULT_LOG = Path("/mnt/data/Vodka-Legacy/logs/last.log")

RE_CARD_TIMES = re.compile(
    r"the card's time by what ran \(LARP_CARD_TIMES\), per frame over (\d+) frames: "
    r"graphics queue ([0-9.]+) ms in (\d+) kinds, compute queue ([0-9.]+) ms in (\d+) kinds, "
    r"([0-9.]+) marks not taken \(list full\); the heaviest as ms a frame \(stretches a frame, the longest stretch in ms\): "
    r"(.*?); the draws of all pipelines by their last stage's program \(the pixel program where there is one\), "
    r"the heaviest thirty of (\d+) as ms a frame: (.*)$"
)

RE_ENTRY = re.compile(r"^(.*)\s+([0-9.]+)\s+\(([0-9.]+),\s+([0-9.]+)\)$")
RE_DRAW_ENTRY = re.compile(r"^(.*)\s+([0-9.]+)$")


def strip_ansi(s: str) -> str:
    return re.sub(r"\x1b\[[0-9;]*m", "", s)


def parse_log(path: Path):
    if not path.exists():
        print(f"ERROR: log not found: {path}", file=sys.stderr)
        sys.exit(1)

    text = strip_ansi(path.read_text(encoding="utf-8", errors="replace"))
    lines = text.splitlines()

    health = {
        "heap_scatter": None,
        "mesh_depth_pack": None,
        "world_lighting_cache": None,
        "ambient_errors": [],
        "shader_replace": None,
        "settings_warns": [],
        "card_mem_lines": [],
        "fps_lines": [],
    }

    windows = []
    waits_lines = []

    for line in lines:
        if "heap scatter:" in line:
            health["heap_scatter"] = line.strip()
        elif "mesh depth packing" in line:
            health["mesh_depth_pack"] = line.strip()
        elif "world lighting cache:" in line:
            health["world_lighting_cache"] = line.strip()
        elif "ambient" in line.lower() and (" WARN " in line or " ERROR " in line):
            health["ambient_errors"].append(line.strip())
        elif "shader replacements: folder read" in line:
            health["shader_replace"] = line.strip()
        elif "WARN" in line and "settings.ini" in line:
            health["settings_warns"].append(line.strip())
        elif "the time submissions stood sent and not begun (LARP_CARD_TIMES)" in line:
            waits_lines.append(line.strip())

        m = RE_CARD_TIMES.search(line)
        if m:
            frames = int(m.group(1))
            gfx_ms = float(m.group(2))
            gfx_kinds = int(m.group(3))
            cmp_ms = float(m.group(4))
            cmp_kinds = int(m.group(5))
            dropped = float(m.group(6))
            heaviest_raw = m.group(7)
            draws_total = int(m.group(8))
            draws_raw = m.group(9)

            passes = []
            for item in heaviest_raw.split("; "):
                em = RE_ENTRY.match(item.strip())
                if em:
                    passes.append(
                        (em.group(1), float(em.group(2)), float(em.group(3)), float(em.group(4)))
                    )

            draws = []
            for item in draws_raw.split("; "):
                dm = RE_DRAW_ENTRY.match(item.strip())
                if dm:
                    draws.append((dm.group(1), float(dm.group(2))))

            windows.append(
                {
                    "frames": frames,
                    "gfx_ms": gfx_ms,
                    "gfx_kinds": gfx_kinds,
                    "cmp_ms": cmp_ms,
                    "cmp_kinds": cmp_kinds,
                    "dropped": dropped,
                    "passes": passes,
                    "draws_total": draws_total,
                    "draws": draws,
                }
            )

    return health, windows, waits_lines


def print_report(path: Path, health: dict, windows: list, waits_lines: list, top_n: int, last_only: bool):
    print(f"=== Vodka Legacy Log Audit: {path} ===\n")
    print("[Health Checks]")
    print(f"  shader-replace : {health['shader_replace'] or 'NOT FOUND'}")
    print(f"  heap scatter   : {health['heap_scatter'] or 'NOT FOUND'}")
    print(f"  mesh depth pack: {health['mesh_depth_pack'] or 'NOT FOUND'}")
    print(f"  ambient cache  : {health['world_lighting_cache'] or 'NOT FOUND'}")
    print(f"  ambient errors : {len(health['ambient_errors'])}")
    for e in health["ambient_errors"][:3]:
        print(f"    ! {e}")
    print(f"  settings WARNs : {len(health['settings_warns'])}")
    for w in health["settings_warns"][:5]:
        print(f"    ! {w}")

    if not windows:
        print("\n[LARP_CARD_TIMES] No timestamp windows found in log.")
        print("  Run with: LARP_CARD_TIMES=1 /mnt/data/Vodka-Legacy/play-vodka.sh --bench after")
        return

    selected = [windows[-1]] if last_only else windows
    total_frames = sum(w["frames"] for w in selected)
    avg_gfx = sum(w["gfx_ms"] * w["frames"] for w in selected) / max(total_frames, 1)
    avg_cmp = sum(w["cmp_ms"] * w["frames"] for w in selected) / max(total_frames, 1)
    avg_drop = sum(w["dropped"] * w["frames"] for w in selected) / max(total_frames, 1)

    mode_label = f"LAST window ({selected[0]['frames']} frames)" if last_only else f"ALL {len(selected)} windows ({total_frames} frames)"
    print(f"\n[LARP_CARD_TIMES — {mode_label}]")
    print(f"  Graphics queue : {avg_gfx:.2f} ms/frame")
    print(f"  Compute queue  : {avg_cmp:.2f} ms/frame")
    print(f"  Total (gfx+cmp): {avg_gfx + avg_cmp:.2f} ms/frame  |  dropped marks/frame: {avg_drop:.1f}")

    # Weighted average of passes
    pass_ms = defaultdict(float)
    pass_str = defaultdict(float)
    pass_max = defaultdict(float)
    for w in selected:
        f = w["frames"]
        for name, ms, stretches, longest in w["passes"]:
            pass_ms[name] += ms * f
            pass_str[name] += stretches * f
            if longest > pass_max[name]:
                pass_max[name] = longest

    ranked_passes = sorted(
        ((name, ms / total_frames, pass_str[name] / total_frames, pass_max[name]) for name, ms in pass_ms.items()),
        key=lambda x: x[1],
        reverse=True,
    )

    denom = max(avg_gfx, 0.001)
    print(f"\n[Top {top_n} GPU Passes (sorted by ms/frame)]")
    print(f"  {'#':>2}  {'ms/frm':>7}  {'%gfx':>6}  {'calls':>6}  {'max_ms':>7}  Pass")
    print(f"  {'--':>2}  {'-------':>7}  {'------':>6}  {'------':>6}  {'-------':>7}  ----")
    for i, (name, ms, calls, mx) in enumerate(ranked_passes[:top_n], 1):
        pct = (ms / denom) * 100.0
        print(f"  {i:>2}  {ms:>7.3f}  {pct:>5.1f}%  {calls:>6.1f}  {mx:>7.3f}  {name}")

    # Summary buckets (mesh_emu, BETWEEN, ambient, water, draws)
    buckets = defaultdict(float)
    for name, ms, _, _ in ranked_passes:
        low = name.lower()
        if "mesh emulation" in low:
            buckets["mesh_emu (all)"] += ms
        elif "between" in low:
            buckets["BETWEEN (gaps/overhead)"] += ms
        elif "ambient" in low:
            buckets["ambient"] += ms
        elif name.startswith("draws:"):
            buckets["draws (graphics)"] += ms
        else:
            buckets["other compute/misc"] += ms

    print("\n[Category Breakdown (from top-40 reported passes)]")
    for k, v in sorted(buckets.items(), key=lambda x: x[1], reverse=True):
        print(f"  {k:<26}: {v:6.2f} ms  ({(v / denom) * 100.0:5.1f}% of gfx)")

    # Weighted average of draws by last-stage shader
    draw_ms = defaultdict(float)
    for w in selected:
        f = w["frames"]
        for name, ms in w["draws"]:
            draw_ms[name] += ms * f

    ranked_draws = sorted(
        ((name, ms / total_frames) for name, ms in draw_ms.items()),
        key=lambda x: x[1],
        reverse=True,
    )
    if ranked_draws:
        print(f"\n[Top {min(top_n, 15)} Shaders (by last stage, ms/frame)]")
        for i, (name, ms) in enumerate(ranked_draws[: min(top_n, 15)], 1):
            print(f"  {i:>2}  {ms:>7.3f} ms  ({(ms / denom) * 100.0:5.1f}%)  {name}")

    if waits_lines:
        print(f"\n[Latest Queue Wait Summary]\n  {waits_lines[-1]}")


def main():
    ap = argparse.ArgumentParser(description="Parse LARP_CARD_TIMES & health checks from Vodka last.log")
    ap.add_argument("log", nargs="?", default=str(DEFAULT_LOG), help="Path to last.log")
    ap.add_argument("--top", type=int, default=15, help="Number of top passes to display (default: 15)")
    ap.add_argument("--last", action="store_true", help="Show only the last 5s measurement window")
    args = ap.parse_args()

    path = Path(args.log)
    health, windows, waits = parse_log(path)
    print_report(path, health, windows, waits, args.top, args.last)


if __name__ == "__main__":
    main()
