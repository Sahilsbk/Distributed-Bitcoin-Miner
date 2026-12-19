# Architecture

The original algorithm is a dynamic boss-worker hash search: a single coordinator assigns increasing, disjoint nonce ranges; workers independently hash the assigned candidates and send back results. The current implementation separates hash computation, worker actors, boss state and CLI validation.

## Protocol

1. A local or remote worker sends `{ready, WorkerPid}`.
2. The boss monitors the worker and assigns a half-open range [start, end), clamped to the finite candidate limit if set.
3. The worker hashes each candidate and collects matches.
4. The worker sends `{done, WorkerPid, Start, End, Results}` to the boss.
5. The boss increments checked and matching counts, optionally prints matches, and sends the next assignment or a stop message.
6. Workers acknowledge stop; once all assigned work is complete and participating workers are stopped, the finite run emits its summary.

The boss accepts completion only from a worker with an active matching range. Duplicate results for a completed assignment are ignored. A monitored active worker failure raises an error, rather than silently omitting its range. The protocol assumes trustworthy workers: it does not independently validate the contents of result messages.

## Complexity and tradeoffs

For N candidates, hashing performs N SHA-256 computations and takes O(N) work for bounded candidate lengths. More precisely, SHA-256 cost scales with input length; the decimal nonce representation grows logarithmically. The boss issues approximately ceil(N / chunk_size) chunks. Each worker buffers at most one chunk of matching hashes, so worst-case match storage grows as O(workers × chunk_size), in addition to per-worker process state. Difficulty zero matches every candidate; higher difficulties usually produce far fewer matches.

Parallelism reduces computation time subject to available schedulers, physical cores, runtime overhead and network conditions. Smaller chunks improve work distribution but increase message frequency; larger chunks amortize coordination costs but can produce tail imbalance. The central boss and serialized console output can bottleneck high match rates.

The original continuous-search approach is retained, but finite mode adds a deterministic stopping point and meaningful work accounting.
