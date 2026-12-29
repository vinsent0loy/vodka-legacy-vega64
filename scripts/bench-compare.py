#!/usr/bin/env python3
"""Summarize or compare Vodka LARP_BENCH_CSV + paired .log runs (A/B profiling)."""
import argparse
import csv
import datetime
import math
import re
import statistics
from pathlib import Path

RE_ANSI = re.compile(r"\x1b\[[0-9;]*m")
RE_TS = re.compile(r"^(\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}\.\d+Z)")
RE_SC_START = re.compile(r"SCENE_START\s+scene=(\S+)\s+utc_ms=(\d+)")
RE_SC_END = re.compile(
    r"SCENE_END\s+scene=(\S+)\s+utc_ms=(\d+)\s+frames=(\d+)\s+avg_fps=([\d.]+)\s+low1_fps=([\d.]+)\s+p99_ms=([\d.]+)"
)

RE_HOST = re.compile(
    r"larp_gpu::host:\s+([\d.]+)\s+fps,\s+([\d.]+)\s+ms/frame\s+\(([\d.]+)\s+ms preparing.*?,\s+(\d+)\s+draws/frame"
)
RE_MESH = re.compile(
    r"mesh_emu/frame:.*?flushes=(\d+)\s+\(avg_batch=([\d.]+),\s+arena_ovf=(\d+)\).*?imm_global=(\d+)"
)
RE_HWM = re.compile(
    r"mesh HWM/frame:.*?gpu_clipped=([\d.]+),\s+arena_dyn_ovf=([\d.]+),\s+peak_arena_mb=([\d.]+)"
)
RE_ORDER = re.compile(
    r"mesh ordering causes/frame:.*?sync=([\d.]+).*?imm_mesh=([\d.]+).*?with_st=([\d.]+),\s+hoisted=([\d.]+)"
)
RE_CARRIERS = re.compile(
    r"carriers a frame:\s+([\d.]+)\s+title recordings sent in\s+([\d.]+)\s+host lists\s+\(([\d.]+)\s+a list"
)


def pct(vals, p):
    if not vals:
        return 0.0
    s = sorted(vals)
    idx = min(len(s) - 1, max(0, int(math.ceil(len(s) * p)) - 1))
    return s[idx]


def parse_log(log_path: Path, min_draws: int = 500, max_fps: float = 40.0):
    if not log_path.is_file():
        return None
    fps_all, fps_heavy, prep_ms, draws = [], [], [], []
    avg_batch, flushes, arena_ovf, imm_global = [], [], [], []
    gpu_clipped, arena_dyn_ovf, peak_arena_mb = [], [], []
    sync_c, with_st_c, hoisted_c, carrier_ratio = [], [], [], []
    in_gameplay = False
    with log_path.open("rb") as f:
        for raw in f:
            line = RE_ANSI.sub("", raw.decode("utf-8", errors="ignore"))
            m = RE_HOST.search(line)
            if m:
                d = int(m.group(4))
                fps_v = float(m.group(1))
                if d >= min_draws and fps_v <= max_fps:
                    in_gameplay = True
                    fps_all.append(fps_v)
                    if d >= 5000:
                        fps_heavy.append(fps_v)
                    prep_ms.append(float(m.group(3)))
                    draws.append(d)
                else:
                    in_gameplay = False
                continue
            if not in_gameplay:
                continue
            if m := RE_MESH.search(line):
                flushes.append(int(m.group(1)))
                avg_batch.append(float(m.group(2)))
                arena_ovf.append(int(m.group(3)))
                imm_global.append(int(m.group(4)))
            elif m := RE_HWM.search(line):
                gpu_clipped.append(float(m.group(1)))
                arena_dyn_ovf.append(float(m.group(2)))
                peak_arena_mb.append(float(m.group(3)))
            elif m := RE_ORDER.search(line):
                sync_c.append(float(m.group(1)))
                with_st_c.append(float(m.group(3)))
                hoisted_c.append(float(m.group(4)))
            elif m := RE_CARRIERS.search(line):
                if float(m.group(1)) >= 50.0:
                    carrier_ratio.append(float(m.group(3)))
    if not fps_all:
        return None
    med = lambda xs: statistics.median(xs) if xs else 0.0
    return {
        "blocks": len(fps_all),
        "log_fps_med": med(fps_all),
        "log_fps_heavy": med(fps_heavy),
        "heavy_blocks": len(fps_heavy),
        "draws_med": med(draws),
        "prep_ms_med": med(prep_ms),
        "avg_batch_med": med(avg_batch),
        "flushes_med": med(flushes),
        "arena_ovf_med": med(arena_ovf),
        "imm_global_med": med(imm_global),
        "gpu_clipped_max": max(gpu_clipped) if gpu_clipped else 0.0,
        "arena_dyn_ovf_max": max(arena_dyn_ovf) if arena_dyn_ovf else 0.0,
        "peak_arena_mb": max(peak_arena_mb) if peak_arena_mb else 0.0,
        "sync_med": med(sync_c),
        "with_st_med": med(with_st_c),
        "hoisted_med": med(hoisted_c),
        "carrier_ratio": med(carrier_ratio),
    }


def load_run(path: Path, skip_sec: float, min_fps: float, max_fps: float, min_draws: int):
    if path.suffix.lower() == ".log":
        lg = parse_log(path, min_draws=min_draws, max_fps=max_fps)
        if not lg:
            raise SystemExit(f"No gameplay blocks (>= {min_draws} draws, <= {max_fps} FPS) in {path}")
        return {"name": path.name, "csv": None, "log": lg}

    frames_ms, vram_mb, heapfeed_us, prep_us = [], [], [], []
    pruned_max, scoped_max = 0, 0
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
            fps_v = 1000.0 / ft_ms
            if fps_v < min_fps or fps_v > max_fps:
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
    csv_m = {
        "frames": len(frames_ms),
        "avg_fps": 1000.0 / avg_ms,
        "med_fps": 1000.0 / pct(frames_ms, 0.50),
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
    paired_log = path.with_suffix(".log")
    return {"name": path.name, "csv": csv_m, "log": parse_log(paired_log, min_draws=min_draws, max_fps=max_fps)}


def print_one(r):
    print(f"=== {r['name']} ===")
    c = r["csv"]
    if c:
        print(f"  Frames:    {c['frames']} (gameplay)")
        print(f"  Avg / Med: {c['avg_fps']:6.2f} / {c['med_fps']:6.2f} FPS  ({c['avg_ms']:.2f} / {c['p50_ms']:.2f} ms)")
        print(f"  1% / 0.1%: {c['low1_fps']:6.2f} / {c['low01_fps']:6.2f} FPS  (p95={c['p95_ms']:.2f} ms, p99={c['p99_ms']:.2f} ms)")
        print(f"  VRAM:      avg {c['vram_avg']:.0f} MiB / max {c['vram_max']:.0f} MiB")
        print(f"  CPU avg:   prep={c['prep_avg']:.0f} us, heapfeed={c['heapfeed_avg']:.0f} us")
    lg = r["log"]
    if lg:
        heavy = f" | heavy(>=5k draws, n={lg['heavy_blocks']}): {lg['log_fps_heavy']:.2f} FPS" if lg["heavy_blocks"] else ""
        print(f"  Log ({lg['blocks']}x5s): med {lg['log_fps_med']:.2f} FPS @ {lg['draws_med']:.0f} draws, prep={lg['prep_ms_med']:.1f} ms{heavy}")
        print(f"  Mesh med:  avg_batch={lg['avg_batch_med']:.1f}, flushes={lg['flushes_med']:.0f}, arena_ovf={lg['arena_ovf_med']:.0f}, imm_global={lg['imm_global_med']:.0f}")
        print(f"  Stage2C:   peak_arena={lg['peak_arena_mb']:.1f} MiB, dyn_ovf_max={lg['arena_dyn_ovf_max']:.2f}, gpu_clipped_max={lg['gpu_clipped_max']:.2f}")
        print(f"  Order/Car: sync={lg['sync_med']:.1f}, with_st={lg['with_st_med']:.1f}, hoisted={lg['hoisted_med']:.1f}, carriers={lg['carrier_ratio']:.2f}x")


def print_scenes_report(scenes_log: Path, vodka_log: Path):
    if not scenes_log.is_file():
        return
    # Grab the latest BENCH_RUN_START..END block
    runs = []
    cur = []
    starts = {}
    for line in scenes_log.read_text(errors="ignore").splitlines():
        if "BENCH_RUN_START" in line:
            if cur:
                runs.append(cur)
            cur = []
            starts = {}
        elif m := RE_SC_START.search(line):
            starts[m.group(1)] = int(m.group(2))
        elif m := RE_SC_END.search(line):
            sc = m.group(1)
            cur.append({
                "scene": sc,
                "t0": starts.get(sc, 0),
                "t1": int(m.group(2)),
                "frames": int(m.group(3)),
                "avg_fps": float(m.group(4)),
                "low1_fps": float(m.group(5)),
                "p99_ms": float(m.group(6)),
            })
    if cur:
        runs.append(cur)
    if not runs:
        return
    latest = runs[-1]
    print(f"\n=== ФИКСИРОВАННЫЕ СЦЕНЫ ({scenes_log.name}, последний прогон) ===")
    # Correlate UTC windows with vodka_log if present
    vlines = []
    if vodka_log.is_file():
        with vodka_log.open("rb") as f:
            for raw in f:
                s = RE_ANSI.sub("", raw.decode("utf-8", errors="ignore"))
                if m := RE_TS.match(s):
                    try:
                        ts = int(datetime.datetime.fromisoformat(m.group(1).replace("Z", "+00:00")).timestamp() * 1000)
                        vlines.append((ts, s))
                    except ValueError:
                        pass
    for sc in latest:
        draws, preps, batches, ovfs = [], [], [], []
        for ts, s in vlines:
            if sc["t0"] <= ts <= sc["t1"]:
                if m := RE_HOST.search(s):
                    draws.append(int(m.group(4)))
                    preps.append(float(m.group(3)))
                elif m := RE_MESH.search(s):
                    batches.append(float(m.group(2)))
                    ovfs.append(int(m.group(3)))
        extra = ""
        if draws:
            extra = (
                f" | vodka: draws={statistics.median(draws):.0f}, prep={statistics.median(preps):.1f}ms"
                + (f", batch={statistics.median(batches):.1f}, ovf={statistics.median(ovfs):.0f}" if batches else "")
            )
        print(
            f"  {sc['scene']:12s}: Avg {sc['avg_fps']:5.2f} FPS | 1% low {sc['low1_fps']:5.2f} FPS "
            f"(p99={sc['p99_ms']:5.1f} ms, {sc['frames']}f){extra}"
        )


def main():
    ap = argparse.ArgumentParser(description="Summarize or A/B compare Vodka --bench CSV / .log runs")
    ap.add_argument("files", nargs="+", type=Path)
    ap.add_argument("--skip-sec", type=float, default=25.0, help="Skip initial loading seconds in CSV")
    ap.add_argument("--min-fps", type=float, default=4.0, help="Ignore load stalls below this FPS")
    ap.add_argument("--max-fps", type=float, default=40.0, help="Ignore >40 FPS menu/pause/loading frames in CSV and .log")
    ap.add_argument("--min-draws", type=int, default=500, help="Min draws/frame to count as gameplay in .log")
    ap.add_argument("--scenes-log", type=Path, default=Path("/mnt/data/Vodka-Legacy/logs/bench_scenes.log"))
    args = ap.parse_args()

    runs = [load_run(p, args.skip_sec, args.min_fps, args.max_fps, args.min_draws) for p in args.files]
    for r in runs:
        print_one(r)
    if len(runs) == 1:
        v_log = args.files[0].with_suffix(".log") if args.files[0].suffix.lower() != ".log" else args.files[0]
        print_scenes_report(args.scenes_log, v_log)
    if len(runs) == 2:
        a, b = runs
        print("\n=== A/B РАЗНИЦА (B vs A) ===")
        if a["csv"] and b["csv"]:
            ca, cb = a["csv"], b["csv"]
            dfps = cb["avg_fps"] - ca["avg_fps"]
            pct_fps = (cb["avg_fps"] / ca["avg_fps"] - 1.0) * 100.0
            print(f"  Avg FPS:   {dfps:+.2f} ({pct_fps:+.1f}%) | frametime {cb['avg_ms'] - ca['avg_ms']:+.2f} ms")
            print(f"  1% low:    {cb['low1_fps'] - ca['low1_fps']:+.2f} FPS (p99 {cb['p99_ms'] - ca['p99_ms']:+.2f} ms)")
            print(f"  VRAM max:  {cb['vram_max'] - ca['vram_max']:+.0f} MiB")
        if a["log"] and b["log"]:
            la, lb = a["log"], b["log"]
            print(f"  Log FPS:   {lb['log_fps_med'] - la['log_fps_med']:+.2f} FPS | prep {lb['prep_ms_med'] - la['prep_ms_med']:+.1f} ms")
            print(f"  Mesh:      avg_batch {lb['avg_batch_med'] - la['avg_batch_med']:+.1f}, flushes {lb['flushes_med'] - la['flushes_med']:+.0f}, arena_ovf {lb['arena_ovf_med'] - la['arena_ovf_med']:+.0f}")


if __name__ == "__main__":
    main()
