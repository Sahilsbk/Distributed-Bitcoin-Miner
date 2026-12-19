"""Exercise a real distributed-Erlang connection between two local OS processes."""
import os
import pathlib
import select
import subprocess
import unittest
from test_miner import ROOT, MINER, ENV, expected, parse_output


class DistributedTest(unittest.TestCase):
    def test_remote_worker(self):
        suffix = os.getpid()
        server_node = f"miner_server_{suffix}@127.0.0.1"
        worker_node = f"miner_worker_{suffix}@127.0.0.1"
        server_env = dict(ENV, MINER_NODE=server_node)
        worker_env = dict(ENV, MINER_NODE=worker_node)
        # No local workers: all candidate processing must occur on the remote node.
        with subprocess.Popen([str(MINER), "mine", "1", "--workers", "0",
                               "--limit", "1000", "--chunk", "37", "--prefix", "remote"],
                              cwd=ROOT, env=server_env, text=True,
                              stdout=subprocess.PIPE, stderr=subprocess.PIPE) as server:
            try:
                ready, _, _ = select.select([server.stderr], [], [], 20)
                self.assertTrue(ready, "Server did not report readiness")
                self.assertIn("READY", server.stderr.readline())
                worker = subprocess.run([str(MINER), "worker", server_node,
                                         "--workers", "1"], cwd=ROOT, env=worker_env,
                                        capture_output=True, text=True, timeout=60)
                out, err = server.communicate(timeout=30)
                self.assertEqual(worker.returncode, 0, worker.stderr)
                self.assertEqual(worker.stdout, "")
                self.assertEqual(server.returncode, 0, err)
                actual, summary = parse_output(out)
                wanted = expected("remote", 1000, 1)
                self.assertEqual(actual, wanted)
                self.assertEqual(summary, (1000, len(wanted)))
            finally:
                if server.poll() is None:
                    server.kill()
                    server.communicate()


if __name__ == "__main__":
    unittest.main(verbosity=2)
