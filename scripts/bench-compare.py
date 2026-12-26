#!/usr/bin/env python3
"""Summarize or compare Vodka LARP_BENCH_CSV runs."""
import argparse
import csv
import math
import statistics
import sys
from pathlib import Path


def pct(vals, p):
    if not vals:
        return 0.0
    s = sorted(vals)
    idx = min(len(s) - 1, max(0, int(math.ceil(len(s) * p)) - 1))
    return s[idx]


def load_run(path: Path, skip_sec: float, min_fps: float):
    frames_ms = []
    vram_mb = []
    heapfeed_us = []
    prep_us = []
    pruned_max = 0
    scoped_max = 0
    with path.open("r", newline="") as f:
        r = csv.DictReader(f)
        for row in r:
            try:
                t_sec = int(row["elapsed_us"]) / 1e6
                ft_us = int(row["frame_us"])
            except (KeyError, ValueError):
                continue
            if t_sec < skip_sec or ft_us <= 0:
                continue
            ft_ms = ft_us / 1000.0
            if 1000.0 / ft_ms < min_fps:
                continue
            frames_ms.append(ft_ms)
            if row.get("local_used_bytes"):
                vram_mb.append(int(row["local_used_bytes"]) / (1024 * 1024))
            if row.get("heapfeed_us"):
                heapfeed_us.append(int(row["heapfeed_us"]))
            if row.get("submission_prepare_us"):
                prep_us.append(int(row["submission_prepare_us"]))
            if row.get("mesh_pruned_draws_total"):
                pruned_max = max(pruned_max, int(row["mesh_pruned_draws_total"]))
            if row.get("mesh_scoped_barriers_total"):
                scoped_max = max(scoped_max, int(row["mesh_scoped_barriers_total"]))
    if not frames_ms:
        raise SystemExit(f"No valid frames in {path} after {skip_sec}s")
    avg_ms = statistics.mean(frames_ms)
    return {
        "name": path.name,
        "frames": len(frames_ms),
        "avg_fps": 1000.0 / avg_ms,
        "avg_ms": avg_ms,
        "p50_ms": pct(frames_ms, 0.50),
        "p95_ms": pct(frames_ms, 0.95),
        "p99_ms": pct(frames_ms, 0.99),
        "low1_fps": 1000.0 / pct(frames_ms, 0.99),
        "low01_fps": 1000.0 / pct(frames_ms, 0.999),
        "vram_avg": statistics.mean(vram_mb) if vram_mb else 0.0,
        "vram_max": max(vram_mb) if vram_mb else 0.0,
        "heapfeed_avg": statistics.mean(heapfeed_us) if heapfeed_us else 0.0,
        "prep_avg": statistics.mean(prep_us) if prep_us else 0.0,
        "pruned_total": pruned_max,
        "scoped_total": scoped_max,
    }


def print_one(m):
    print(f"=== {m['name']} ({m['frames']} кадров) ===")
    print(f"  Avg FPS:   {m['avg_fps']:6.2f}  ({m['avg_ms']:.2f} ms)")
    print(f"  1% low:    {m['low1_fps']:6.2f}  (p99={m['p99_ms']:.2f} ms, p95={m['p95_ms']:.2f} ms)")
    print(f"  0.1% low:  {m['low01_fps']:6.2f}")
    print(f"  VRAM:      avg {m['vram_avg']:.0f} MiB / max {m['vram_max']:.0f} MiB")
    print(f"  CPU avg:   prep={m['prep_avg']:.0f} us, heapfeed={m['heapfeed_avg']:.0f} us")
    print(f"  Mesh tot:  pruned={m['pruned_total']}, scoped_barriers={m['scoped_total']}")


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("files", nargs="+", type=Path)
    ap.add_argument("--skip-sec", type=float, default=20.0, help="Skip initial loading seconds")
    ap.add_argument("--min-fps", type=float, default=2.0, help="Ignore pause/load stalls below this FPS")
    args = ap.parse_args()

    runs = [load_run(p, args.skip_sec, args.min_fps) for p in args.files]
    for r in runs:
        print_one(r)
    if len(runs) == 2:
        a, b = runs
        dfps = b["avg_fps"] - a["avg_fps"]
        pct_fps = (b["avg_fps"] / a["avg_fps"] - 1.0) * 100.0
        dlow = b["low1_fps"] - a["low1_fps"]
        dms = b["avg_ms"] - a["avg_ms"]
        print("\n=== РАЗНИЦА (B vs A) ===")
        print(f"  Avg FPS:  {dfps:+.2f} ({pct_fps:+.1f}%) | frametime {dms:+.2f} ms")
        print(f"  1% low:   {dlow:+.2f} FPS")
        print(f"  VRAM max: {b['vram_max'] - a['vram_max']:+.0f} MiB")


if __name__ == "__main__":
    main()
