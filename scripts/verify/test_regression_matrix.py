#!/usr/bin/env python3
"""Mutate the matrix, its inputs and the browser report without touching the desktop."""
from datetime import datetime, timezone
import json
from pathlib import Path
import tempfile
import time
import unittest

import regression_matrix as matrix


class Matrix(unittest.TestCase):
    def setUp(self):
        self.rows = matrix.features(True)
        self.checks = {k: "PASS" for keys in self.rows.values() for k in keys}

    def code(self, strict=True):
        return matrix.evaluate(self.rows, self.checks, strict)[1]

    def test_every_id_required(self):
        self.assertEqual(len(self.rows), 30)
        self.assertEqual(self.code(), 0)
        for fid in list(self.rows):
            with self.subTest(fid=fid):
                keys = self.rows.pop(fid)
                self.assertEqual(self.code(False), 1)
                self.rows[fid] = keys

    def test_each_label_required(self):
        for key in list(self.checks):
            with self.subTest(key=key):
                self.checks.pop(key)
                self.assertEqual(self.code(False), 1)
                for value in ("FAIL", "MISSING", "SKIP"):
                    self.checks[key] = value
                    self.assertEqual(self.code(False), 1)
                self.checks[key] = "BLOCKED"
                self.assertEqual(self.code(), 1)
                self.checks[key] = "PASS"

    def test_unmapped_checks(self):
        extra = ("site", "desktop-light", "unexpected")
        self.checks[extra] = "BLOCKED"
        self.assertEqual(self.code(False), 2)
        self.assertEqual(self.code(), 1)
        self.checks[extra] = "FAIL"
        self.assertEqual(self.code(False), 1)

    def test_only_live_parts_may_block(self):
        self.rows = matrix.features(False)
        self.checks = {k: "PASS" for keys in self.rows.values() for k in keys}
        for key in matrix.LIVE_KEYS | set(self.rows["F11"]):
            self.checks[key] = "BLOCKED"
        self.assertEqual(self.code(False), 0)
        self.assertEqual(self.code(), 1)
        self.checks[self.rows["F16"][0]] = "BLOCKED"
        self.assertEqual(self.code(False), 2)

    def test_accessibility_cannot_excuse_socket_or_disconnect(self):
        self.checks["mcp", "mcp", "AX look and writes"] = "BLOCKED"
        self.checks[matrix.AGENTS, "F28", "fixture"] = "BLOCKED"
        for k in self.rows["F28"]:
            self.checks.pop(k)
        self.assertEqual(self.code(False), 0)
        self.assertEqual(self.code(), 1)
        for fid in ("F24", "F25"):
            key = self.rows[fid][0]
            del self.checks[key]
            self.assertEqual(self.code(False), 1)
            self.checks[key] = "PASS"

    def test_browser(self):
        text = "# Wield end-to-end run\n\nApp: Wield\n\n| Result | Check | Expected | Actual |\n| --- | --- | --- | --- |\n"
        for _, _, label in self.rows["F11"]:
            text += f"| PASS | {label} | one | one |\n"
        self.assertEqual(matrix.browser(text), dict.fromkeys(self.rows["F11"], "PASS"))
        self.assertIn("FAIL", matrix.browser(text.replace("PASS", "FAIL", 1)).values())

    def test_stale_report(self):
        start = time.time()
        when = datetime.now(timezone.utc).strftime("%Y-%m-%d %H:%M:%S UTC")
        facts = {"Commit": "abcdef0", "When": when}
        data = dict(name="app", facts=facts, checks=[dict(result="PASS")], verdict="PASS")
        with tempfile.TemporaryDirectory() as root:
            path = Path(root) / "report.json"
            path.write_text(json.dumps(data))
            self.assertEqual(matrix.fresh(path, "app", "abcdef0", start), data["checks"])
            for mutation in ({"Commit": "1234567"}, {"When": "2020-01-01 00:00:00 UTC"},
                             {"When": "2099-01-01 00:00:00 UTC"}):
                path.write_text(json.dumps(dict(data, facts={**facts, **mutation})))
                with self.assertRaises(ValueError):
                    matrix.fresh(path, "app", "abcdef0", start)


if __name__ == "__main__":
    unittest.main()
