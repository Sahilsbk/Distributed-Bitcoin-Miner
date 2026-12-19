# Distributed deployment

Use only machines you own or are authorized to use, on a trusted private network. Distributed Erlang's default transport is not encrypted; do not expose its distribution ports or EPMD to the public Internet. The Erlang cookie provides node authentication, not traffic encryption.

## Prerequisites

- Compile the repository on every participating machine using `make`.
- Ensure named nodes can resolve and reach one another.
- Configure each machine with the same privately managed Erlang cookie (normally in `~/.erlang.cookie` with owner-only access). Never commit the cookie or place it in commands shared publicly.
- Allow EPMD and the Erlang distribution connection between the trusted hosts. Local firewall configuration varies by OS.

## Two physical machines

Replace SERVER_IP and WORKER_IP with the reachable addresses of your machines.

Server:

```bash
MINER_NODE=server@SERVER_IP ./miner mine 4 --workers 4
```

Remote worker:

```bash
MINER_NODE=worker@WORKER_IP ./miner worker server@SERVER_IP --workers 4
```

The server prints matching candidates. The worker receives the prefix and difficulty with each range. Stop the server when finished; continuous work otherwise consumes CPU indefinitely. A remote client exits with an error if the boss disappears unexpectedly.

## Single-machine distributed demonstration

Open two terminals in the repository. Start the server first:

```bash
MINER_NODE=server@127.0.0.1 ./miner mine 2 --workers 0 --limit 100000 --chunk 10000
```

Then start a worker in the second terminal:

```bash
MINER_NODE=worker@127.0.0.1 ./miner worker server@127.0.0.1 --workers 1
```

The zero-worker setting ensures all hashing happens on the second Erlang node. The server reports exactly 100,000 checked candidates on successful completion. Start clients before a finite workload is exhausted; clients arriving after the boss exits cannot join that run.

The automated distributed integration test uses this same topology, with unique node names and a smaller workload.
