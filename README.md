# Distributed Bitcoin Miner

An Erlang proof-of-work mining simulator built around the actor model. A central boss allocates disjoint nonce ranges to lightweight worker processes, enabling parallel SHA-256 computation on one machine or across multiple connected Erlang nodes.

This is a standalone hash-search simulator, not a Bitcoin network client: it does not construct blocks, join mining pools, submit transactions, or generate cryptocurrency.

## Features

- Boss-worker message passing with dynamic, non-overlapping work allocation.
- Configurable SHA-256 difficulty (0–64 leading hexadecimal zero characters).
- Local parallelism using lightweight Erlang processes; defaults to the number of online schedulers.
- Remote workers using distributed Erlang, with results returned to the server.
- Adjustable work-unit size, worker count and candidate prefix.
- Continuous mining and finite, reproducible workloads.
- Centralized output, match counters, elapsed time and quiet benchmark mode.
- Independent hash verification, automated tests and reproducible performance experiments.

## Architecture

```mermaid
flowchart TD
    C["Command-line interface"] --> B["Boss actor: range cursor"]
    B -->|Work range| W1["Local worker 1"]
    B -->|Work range| W2["Local worker N"]
    B -->|Distributed Erlang| R["Remote worker"]
    W1 -->|Chunk results / request next| B
    W2 -->|Chunk results / request next| B
    R -->|Chunk results / request next| B
    B --> O["Candidate output and summary"]
```

Workers compute candidates as `prefix;nonce`, encode SHA-256 digests as lowercase hexadecimal, and select hashes with the requested number of leading zeros. Each chunk result is returned to the boss; workers receive another range or stop when no work remains. Output ordering can vary across runs, while the set of matches for a fixed prefix, difficulty and finite range stays deterministic.

## Build and run

Requirements: Erlang/OTP 27 or newer, GNU Make, and Python 3 for tests and benchmarks.

```bash
make
./miner mine 4 --limit 1000000
```

On macOS, if Erlang is not installed, use your preferred package manager (for example, `brew install erlang`). Check with `erl -version`.

Each matching line contains the candidate and lowercase SHA-256 digest separated by a tab. A finite run ends with a summary:

```text
SUMMARY checked=1000000 matches=... elapsed_ms=...
```

The summary above illustrates the output format, not a measured run.

### Continuous versus finite mode

```bash
# Continuous search; stop with Ctrl+C.
./miner mine 4

# Search exactly the first 1,000,000 candidates using 4 workers.
./miner mine 4 --workers 4 --chunk 10000 --limit 1000000 --prefix demo

# Suppress individual hash lines for benchmarking.
./miner mine 4 --workers 4 --limit 1000000 --quiet
```

| Option | Meaning |
|---|---|
| difficulty | Required leading hexadecimal zero characters, 0–64 |
| --limit | Number of candidates, starting at nonce zero; omitted for continuous mode |
| --workers | Number of local workers; defaults to online Erlang schedulers |
| --chunk | Candidate count per assignment; default 100,000 |
| --prefix | Printable ASCII candidate prefix; default miner |
| --quiet | Print summary only (finite mode recommended) |

One leading hexadecimal zero represents four zero bits. Difficulty 4 has a probability of approximately 1/65,536 per uniformly distributed hash. Low difficulty can produce very large output.

## Distributed execution

Start named Erlang nodes on trusted machines with matching Erlang cookies and network access. See [distributed setup](docs/distributed.md) for exact commands, security notes and a single-machine demonstration.

The server can compute using its own workers while accepting additional worker processes. Matches are returned to the boss; remote clients print no normal mining output.

## Automated tests

```bash
make test
make test-distributed
```

The local suite compares output against Python's independent SHA-256 implementation, checks complete coverage at difficulty zero, tests partial chunks, worker-count equivalence, quiet mode and invalid arguments. The distributed test starts two separate Erlang OS processes on loopback, using a server with zero local workers to verify that remote computation returns correct results.

GitHub Actions is configured to compile and execute both suites using OTP 27.

## Performance Benchmarks

Benchmarked on an Apple M5 MacBook Air using Erlang/OTP 29
with 10 online schedulers.

Each configuration processes 1,000,000 SHA-256 candidates
at difficulty 4 across three repetitions.

### Parallel Scalability

| Workers | Median Mining Time | Throughput | Speedup |
|---:|---:|---:|---:|
| 1 | 311.581 ms | 3.21 MH/s | 1.00x |
| 2 | 319.931 ms | 3.13 MH/s | 0.97x |
| 4 | 132.208 ms | 7.56 MH/s | 2.36x |
| 8 | 147.556 ms | 6.78 MH/s | 2.11x |

### Performance Highlights

- **7.56 million hashes per second** peak measured throughput.
- **2.36x parallel speedup** compared with a single-worker baseline.
- **57.6% reduction** in median mining runtime.
- **8/8 automated tests passed**, including distributed-node integration.
- Consistent discovery of 18 valid hashes across all benchmark configurations.

### Reproduce the Benchmarks

```bash
make benchmark
```

See [Benchmark Methodology and Results](docs/benchmarks.md)
for detailed experiments, work-unit optimization and limitations.

Performance measurements are specific to the tested hardware
and workload.

## Project structure

```text
src/miner_cli.erl       CLI validation and node startup
src/miner_boss.erl      Range allocation and result aggregation
src/miner_worker.erl    Worker actor protocol
src/miner_hash.erl      Candidate generation and SHA-256 search
tests/                 Correctness, distributed integration and benchmarks
docs/                  Architecture, distributed setup and benchmark methodology
.github/workflows/    CI build and tests
miner                 Shell launcher
Makefile              Build and test commands
```

See [implementation details](docs/architecture.md) for the message protocol and complexity.

## Scope and limitations

The central boss is a single coordinator. This implementation assumes trusted workers and a stable network; workers are not authenticated independently from Erlang node authentication, and results are not rehashed by the boss. An assigned worker failure aborts the run instead of silently claiming complete coverage. There is no persistent checkpointing, automatic reassignment or decentralized consensus. A named server with zero local workers waits for remote workers to join. Continuous quiet mode has no final summary until the process is stopped.
