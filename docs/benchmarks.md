# Performance Benchmarks

## Test Environment

- Device: Apple M5 MacBook Air
- Operating System: macOS
- Erlang/OTP Version: 29
- Online Erlang Schedulers: 10
- Hashing Algorithm: SHA-256
- Execution Model: Actor-based concurrency
- Candidates per Workload: 1,000,000
- Difficulty: 4 leading hexadecimal zeros
- Repetitions per Configuration: 3
- Benchmark Mode: Quiet

## Experiment 1: Parallel Scalability

Fixed work-unit size: 100,000 candidates.

| Workers | Median Mining Time (ms) | Hashes/sec | Speedup | Median CLI Time (ms) |
|---:|---:|---:|---:|---:|
| 1 | 311.581 | 3,209,438 | 1.00x | 444.956 |
| 2 | 319.931 | 3,125,674 | 0.97x | 429.073 |
| 4 | 132.208 | 7,563,839 | 2.36x | 234.798 |
| 8 | 147.556 | 6,777,088 | 2.11x | 252.259 |

## Experiment 2: Work-Unit Optimization

Fixed worker count: 8.

| Chunk Size | Median Mining Time (ms) | Hashes/sec | Median CLI Time (ms) |
|---:|---:|---:|---:|
| 1,000 | 145.158 | 6,889,045 | 246.792 |
| 10,000 | 142.309 | 7,026,962 | 245.279 |
| 100,000 | 152.410 | 6,561,249 | 261.273 |

## Key Findings

- Achieved a peak measured throughput of approximately
  7.56 million SHA-256 candidate hashes per second.
- Achieved a 2.36x speedup using four worker actors
  compared with the single-worker baseline.
- Reduced median mining time by approximately 57.6%
  using four workers.
- Processed one million candidates in a median mining
  time of 132.208 milliseconds in the fastest configuration.
- A chunk size of 10,000 performed best in the eight-worker
  chunk-size experiment.
- All tested configurations produced exactly 18 valid
  hashes for the identical deterministic workload.

## Methodology

Each configuration processes the same one million candidate
nonces using difficulty 4 and the prefix "benchmark".

The worker-count experiment compares parallel scalability
at a fixed work-unit size. The chunk-size experiment evaluates
work allocation granularity at a fixed worker count.

Quiet mode eliminates individual result-printing overhead.
Each configuration is executed three times, with median
runtime used for comparison.

Mining time measures internal computation and coordination.
CLI time additionally includes Erlang VM startup and shutdown.

## Reproduce the Results

```bash
make benchmark
```

For a smaller experiment:

```bash
python3 tests/benchmark.py --limit 200000 --repeats 3 --workers 1 2 4 --chunks 1000 10000 100000
```

## Limitations

Results are hardware- and workload-specific. Performance
may vary with scheduler configuration, CPU contention,
thermal conditions and Erlang runtime behavior.

The experiments measure local parallel hash computation,
not multi-machine network throughput. Additional experiments
are required to establish general scaling behavior and
optimal worker or chunk configurations.