#!/usr/bin/env python3
"""Each original must pass and its single mutation must fail the same Suite A check."""
from pathlib import Path
from tempfile import TemporaryDirectory
import unittest

from mcp_lifecycle import BINARY, SEEDS, TOKEN, launchable, masked, matches, read_only


class Mutations(unittest.TestCase):
    def test_one_unmasked_pixel(self):
        field = bytearray([128, 128, 128, 255] * 240 * 26)
        self.assertTrue(masked(field))
        field[-8:-4] = bytes([0, 0, 0, 255])
        self.assertFalse(masked(field))
        self.assertFalse(masked(b""))

    def test_one_config_byte(self):
        with TemporaryDirectory() as home:
            for path, text in SEEDS.values():
                with self.subTest(path=path):
                    file = Path(home) / path
                    file.parent.mkdir(parents=True, exist_ok=True)
                    original = text.encode()
                    file.write_bytes(original)
                    self.assertTrue(matches(file, original))
                    file.write_bytes(original[:-1] + b" ")
                    self.assertFalse(matches(file, original))

    def test_token_in_argv(self):
        entry = dict(command=str(BINARY), args=["--mcp"], env={TOKEN: "token-file"})
        self.assertTrue(launchable(entry, "token-file"))
        entry["args"].append("ab" * 16)
        self.assertFalse(launchable(entry, "token-file"))

    def test_success_with_denial_text(self):
        reply = dict(isError=True, content=[dict(text="policy: read-only")])
        self.assertTrue(read_only(reply))
        reply["isError"] = False
        self.assertFalse(read_only(reply))


if __name__ == "__main__":
    unittest.main()
