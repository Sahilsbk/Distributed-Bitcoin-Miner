"""Black-box tests; Python hashlib is an independent correctness oracle."""
import hashlib
import os
import pathlib
import re
import subprocess
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[1]
MINER = ROOT / "miner"
ENV = dict(os.environ, ERL_FLAGS="+S 4:4 +SDcpu 2 +SDio 2")
ENV.pop("MINER_NODE", None)


def run_miner(*args, check=True):
    return subprocess.run([str(MINER), *map(str, args)], cwd=ROOT,
                          env=ENV, text=True, capture_output=True,
                          timeout=60, check=check)


def parse_output(output):
    found = {}
    summary = None
    for line in output.splitlines():
        if line.startswith("SUMMARY "):
            m = re.fullmatch(r"SUMMARY checked=(\d+) matches=(\d+) elapsed_ms=([\d.]+)", line)
            assert m, line
            summary = tuple(map(int, m.groups()[:2]))
        else:
            candidate, digest = line.split("\t")
            assert candidate not in found, f"Duplicate candidate: {candidate}"
            found[candidate] = digest
    assert summary is not None, output
    return found, summary


def expected(prefix, count, difficulty):
    found = {}
    for i in range(count):
        candidate = f"{prefix};{i}"
        digest = hashlib.sha256(candidate.encode()).hexdigest()
        if digest.startswith("0" * difficulty):
            found[candidate] = digest
    return found


class MinerTests(unittest.TestCase):
    def verify(self, workers, chunk, limit, difficulty, prefix="test"):
        result = run_miner("mine", difficulty, "--workers", workers,
                           "--chunk", chunk, "--limit", limit, "--prefix", prefix)
        actual, summary = parse_output(result.stdout)
        wanted = expected(prefix, limit, difficulty)
        self.assertEqual(actual, wanted)
        self.assertEqual(summary, (limit, len(wanted)))

    def test_all_candidates_at_difficulty_zero(self):
        self.verify(3, 7, 57, 0)

    def test_single_worker(self):
        self.verify(1, 50, 513, 1)

    def test_parallel_worker_equivalence(self):
        self.verify(4, 37, 3000, 2)

    def test_partial_final_chunk(self):
        self.verify(4, 1000, 11, 0)

    def test_difficulty_64(self):
        self.verify(2, 9, 17, 64)

    def test_quiet_mode(self):
        result = run_miner("mine", 1, "--workers", 2, "--chunk", 17,
                           "--limit", 313, "--prefix", "quiet", "--quiet")
        actual, summary = parse_output(result.stdout)
        self.assertEqual(actual, {})
        self.assertEqual(summary, (313, len(expected("quiet", 313, 1))))

    def test_invalid_options(self):
        for args in (("mine", -1), ("mine", 65), ("mine", "abc"),
                     ("mine", 1, "--chunk", 0), ("mine", 1, "--limit", 0),
                     ("mine", 1, "--workers", 0)):
            with self.subTest(args=args):
                self.assertNotEqual(run_miner(*args, check=False).returncode, 0)


if __name__ == "__main__":
    unittest.main(verbosity=2)
