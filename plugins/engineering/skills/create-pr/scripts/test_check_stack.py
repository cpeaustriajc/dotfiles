import sys
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from check_stack import check


class Stack(unittest.TestCase):
    plan = ["main", "a", "b"]
    bases = {"a": "main", "b": "a"}

    def test_host_capabilities(self):
        for members in (None, ["a", "b"]):
            self.assertIsNone(check(self.plan, dict(bases=self.bases, members=members)))

    def test_bases_alone_do_not_prove_membership(self):
        for members in ([], ["a"], ["b", "a"], ["a", "b", "c"]):
            self.assertTrue(check(self.plan, dict(bases=self.bases, members=members)))

    def test_wrong_base(self):
        self.assertTrue(check(self.plan, dict(bases=dict(self.bases, b="main"), members=None)))

    def test_missing_data(self):
        for data in (dict(bases=self.bases), dict(bases={}, members=None), None):
            with self.assertRaises(ValueError):
                check(self.plan, data)


if __name__ == "__main__":
    unittest.main()
