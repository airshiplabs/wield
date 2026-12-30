#!/usr/bin/env python3
"""Corrupt one Suite B observation at a time. No app, desktop or credentials."""
import struct
import tempfile
import unittest
import zlib
from pathlib import Path
from unittest.mock import Mock

from desktop_regression import GATE, LIVE, badge, covered, dark_toolbar, denied, indicator, rgba, solid, status


def png(center):
    def chunk(kind, data):
        return struct.pack(">I", len(data)) + kind + data + struct.pack(">I", zlib.crc32(kind + data))

    gray = bytes([128, 128, 128, 255])
    row = bytes([0]) + gray * 3
    pixels = row + bytes([0]) + gray + center + gray + row
    return (b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", 3, 3, 8, 6, 0, 0, 0))
            + chunk(b"IDAT", zlib.compress(pixels)) + chunk(b"IEND", b""))


def reply(reason, failed=True):
    return {"isError": failed, "content": [{"text": reason}]}


class Controls(unittest.TestCase):
    def test_missing_live_capture_keeps_offscreen_evidence(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            evidence = Mock()
            evidence.picture_path.return_value = root / "saved.png"
            offscreen = root / "Agents-dark-offscreen.png"
            offscreen.write_bytes(png(bytes([128, 128, 128, 255])))
            dark_toolbar(evidence, root, {"darkOffscreen": True})
            self.assertEqual([call.args[2] for call in evidence.check.call_args_list], [False, True])
            self.assertEqual(evidence.picture_path.return_value.read_bytes(), offscreen.read_bytes())

    def test_pixels(self):
        with tempfile.TemporaryDirectory() as root:
            path = Path(root) / "field.png"
            for pixel, safe in [([128, 128, 128, 255], True), ([255, 0, 0, 255], False),
                                ([128, 128, 128, 240], False), ([160, 160, 160, 255], False)]:
                path.write_bytes(png(bytes(pixel)))
                self.assertEqual(solid(rgba(path), (0, 0, 3, 3)), safe)

    def test_badge(self):
        white = bytes([255] * 4)
        black = bytes([0, 0, 0, 255])
        plain = (28, 20, white * 560)
        data = bytearray(plain[2])
        for y in range(1, 19):
            start = (y * 28 + 1) * 4
            data[start:start+104] = black * 26
        marked = (28, 20, data)
        self.assertFalse(badge(marked, plain, 0, 0))
        for y in range(5, 15):
            start = (y * 28 + 12) * 4
            data[start:start+4] = white
        self.assertTrue(badge(marked, plain, 0, 0))
        self.assertFalse(badge(marked, marked, 0, 0))

    def test_indicators(self):
        rows = [("Accessibility", .8), ("Turn On…", .8), ("Screen Recording", .7), ("• On", .7)]
        for title, granted in (("Accessibility", False), ("Screen Recording", True)):
            self.assertTrue(indicator(rows, title, granted))
            self.assertFalse(indicator(rows, title, not granted))

        for label in ("On", "✓ On", "Turn On…", "Not On", "Off", ""):
            visible = [("Accessibility", .5), (label, .5)]
            self.assertEqual(indicator(visible, "Accessibility", True), label in ("On", "✓ On"))

    def test_occlusion(self):
        state = dict(occluded=True, buttonPresses=0, button={"point": {"x": 5, "y": 5}},
                     occluder=dict(x=0, y=0, width=10, height=10))
        self.assertTrue(covered(state, reply("Target unavailable")))
        self.assertFalse(covered(state, reply("click_point: done", False)))
        self.assertFalse(covered(state, reply("Physical approval required")))
        state["occluder"]["x"] = 6
        self.assertFalse(covered(state, reply("Target unavailable")))

    def test_approval(self):
        state = dict(buttonPresses=0, menuPressed=False)
        refusal = reply("Physical approval required")
        self.assertTrue(denied(state, True, refusal))
        self.assertFalse(denied(state, False, refusal))
        self.assertFalse(denied(state, True, reply("click_point: done", False)))
        state["buttonPresses"] = 1
        self.assertFalse(denied(state, True, refusal))

    def test_blocked(self):
        row = dict(scenario=GATE, check=LIVE[GATE][0], result="BLOCKED")
        self.assertEqual(status([row], strict=False), 0)
        self.assertEqual(status([row], strict=True), 1)
        self.assertEqual(status([dict(row, scenario="settings")], strict=False), 2)
        self.assertEqual(status([dict(row, result="FAIL")], strict=False), 1)


if __name__ == "__main__":
    unittest.main()
