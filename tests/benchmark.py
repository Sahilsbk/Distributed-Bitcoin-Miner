"""Compare worker counts and chunk sizes with exactly the same finite workload."""
import argparse
import csv
import os
import pathlib
import re
import statistics
import subprocess
import sys
import time

ROOT = pathlib.Path(__file__).resolve().parents[1]
parser = argparse.ArgumentParser()
parser.add_argument("--limit", type=int, default=1000000)
parser.add_argument("--repeats", type=int, default=3)
parser.add_argument("--workers", type=int, nargs="+", default=[1, 2, 4, 8])
parser.add_argument("--chunks", type=int, nargs="+", default=[1000, 10000, 100000])
args = parser.parse_args()
if args.limit < 1 or args.repeats < 1 or any(w < 1 for w in args.workers) or any(c < 1 for c in args.chunks):
    parser.error("All workload parameters must be positive")

env = dict(os.environ)
env.pop("MINER_NODE", None)
writer = csv.writer(sys.stdout, lineterminator="\n")
writer.writerow(["experiment", "workers", "chunk", "candidates", "matches",
                 "median_mining_ms", "mining_hashes_per_second", "speedup_vs_one_worker",
                 "median_cli_ms"])
baseline = None
reference_count = None
# Worker-count sweep at fixed chunk size, followed by a chunk sweep at fixed worker count.
configs = [("workers", w, 100000) for w in sorted(set([1, *args.workers]))]
configs += [("chunks", max(args.workers), c) for c in args.chunks]
for experiment, workers, chunk in configs:
    mining, wall = [], []
    for _ in range(args.repeats):
        start = time.perf_counter()
        run = subprocess.run([str(ROOT / "miner"), "mine", "4", "--limit", str(args.limit),
                              "--workers", str(workers), "--chunk", str(chunk),
                              "--prefix", "benchmark", "--quiet"],
                             cwd=ROOT, env=env, capture_output=True, text=True,
                             check=True, timeout=180)
        wall.append((time.perf_counter() - start) * 1000)
        match = re.fullmatch(r"SUMMARY checked=(\d+) matches=(\d+) elapsed_ms=([\d.]+)\s*",
                             run.stdout)
        if not match or int(match[1]) != args.limit:
            raise RuntimeError(f"Unexpected result: {run.stdout}")
        count = int(match[2])
        if reference_count is None:
            reference_count = count
        if count != reference_count:
            raise RuntimeError("Inconsistent match count across equivalent workloads")
        mining.append(float(match[3]))
    median = statistics.median(mining)
    if experiment == "workers" and workers == 1:
        baseline = median
    speedup = f"{baseline / median:.2f}" if experiment == "workers" and median else ""
    throughput = f"{args.limit * 1000 / median:.0f}" if median else ""
    writer.writerow([experiment, workers, chunk, args.limit, count,
                     f"{median:.3f}", throughput, speedup, f"{statistics.median(wall):.3f}"])
    sys.stdout.flush()
