#!/usr/bin/env python3
"""Suite B. Live input requires the desktop permit."""
import base64
from contextlib import nullcontext
import ctypes as ct
import hashlib
import json
import math
import os
from pathlib import Path
import plistlib
import secrets
import shutil
import sys
import uuid

import app
import harness
import mcp
from mcp_client import Client

SETTINGS = "settings_tabs_and_persistence"
PIXELS = "mcp_live_pixels"
OCCLUSION = "mcp_live_occlusion"
GATE = "mcp_live_approval_gate"
VOICE = "voice_live_act"
LIVE = {
    PIXELS: ("F29 opaque password mask and numbered badges", "ScreenCaptureKit needs a live fixture window"),
    OCCLUSION: ("F29 covered point refused and exposed point resolved", "headless bypasses WindowServer occlusion"),
    GATE: ("F30 Return, AXPress and posted clicks cannot approve", "the MCP approval panel needs live input"),
    VOICE: ("F14–F17 Guide, Act, physical approval and Esc", "real menus and window layout need the desktop"),
}
SENSITIVE = ["com.apple.Terminal", "com.agilebits.onepassword7", "com.apple.MobileSMS", "com.apple.systempreferences"]


def check(e, group, label, passed):
    if not e.check(group, label, passed, True, passed):
        raise harness.Failure(label)


def rgba(path):
    """Decode with macOS CoreGraphics. Keep alpha and top-left pixel coordinates."""
    class Rect(ct.Structure):
        _fields_ = [(name, ct.c_double) for name in ("x", "y", "width", "height")]

    cg = ct.CDLL("/System/Library/Frameworks/CoreGraphics.framework/CoreGraphics")
    ptr = ct.c_void_p
    size = ct.c_size_t
    owned = []

    def create(kind, func, *args):
        func.restype = ptr
        value = func(*args)
        if not value:
            raise harness.Failure("could not decode PNG")
        owned.append((getattr(cg, "CG" + kind + "Release"), ptr(value)))
        return ptr(value)

    try:
        source = create("DataProvider", cg.CGDataProviderCreateWithFilename, os.fsencode(path))
        image = create("Image", cg.CGImageCreateWithPNGDataProvider, source, None, False, 0)
        cg.CGImageGetWidth.restype = cg.CGImageGetHeight.restype = size
        w, h = cg.CGImageGetWidth(image), cg.CGImageGetHeight(image)
        if not (0 < w <= 4096 and 0 < h <= 4096):
            raise harness.Failure("invalid image dimensions")
        data = ct.create_string_buffer(w * h * 4)
        space = create("ColorSpace", cg.CGColorSpaceCreateDeviceRGB)
        ctx = create("Context", cg.CGBitmapContextCreate, data, size(w), size(h), size(8), size(4*w), space, 1)
        cg.CGContextDrawImage.argtypes = [ptr, Rect, ptr]
        cg.CGContextDrawImage(ctx, Rect(0, 0, w, h), image)
        return w, h, data.raw
    finally:
        for release, obj in reversed(owned):
            release(obj)


def solid(image, rect):
    width, height, data = image
    l, t, r, b = rect
    if not (0 <= l < r <= width and 0 <= t < b <= height):
        return False
    start = (t * width + l) * 4
    pixel = data[start:start+4]
    if not (pixel[3] == 255 and 100 <= pixel[0] <= 166 and max(pixel[:3]) - min(pixel[:3]) <= 2):
        return False
    row = pixel * (r - l)
    return all(data[(y*width+l)*4:(y*width+r)*4] == row for y in range(t, b))


def badge(image, plain, x, y):
    # Find the 20 px white border, black background and light glyphs inside
    # the brackets. AX button frames can be inset from the AppKit view.
    w, h, data = image
    dark = b"\0\0\0\xff"
    white = b"\xff" * 4
    for top in range(max(0, y-16), min(h-19, y+17)):
        for left in range(max(0, x-16), min(w-26, x+17)):
            start = (top*w+left)*4
            if data[start:start+80] != white*20:
                continue
            inside = start + (w+1)*4
            if data[inside:inside+80] != dark*20 or plain[2][inside:inside+80] == dark*20:
                continue
            if data[start+19*w*4:start+19*w*4+80] != white*20:
                continue
            ink = [data[start+(dy*w+dx)*4] for dy in range(4, 16) for dx in range(10, 17)]
            if sum(v > 180 for v in ink) >= 6 and sum(v < 40 for v in ink) >= 12:
                return True
    return False


def pixels(e, client, state, root):
    view = client.look(ocr="always")
    text = " ".join(item["text"] for item in view["ocr"]).lower()
    check(e, PIXELS, "F26 Vision reads Forest Trail without password",
          view["app"] == mcp.APP and "forest trail" in text and "fixture sample" not in json.dumps(view).lower()
          and any(c["isSecure"] and not c["label"] and not c["registered"] for c in view["elements"]))
    x, y, width, height = view["bounds"]
    images = []
    for marked in (False, True):
        reply = client.tool("screenshot", annotated=marked)
        if reply["isError"]:
            raise harness.Failure("MCP screenshot unavailable")
        meta, image = reply["content"]
        info = json.loads(meta["text"].split("<pointed_content>")[1].split("</pointed_content>")[0])
        if image["type"] != "image" or image["mimeType"] != "image/png" or info["app"] != mcp.APP:
            raise harness.Failure("incorrect capture source")
        path = root / ("marked.png" if marked else "plain.png")
        path.write_bytes(base64.b64decode(image["data"], validate=True))
        w, h, data = rgba(path)
        if info["bounds"] != view["bounds"] or info["annotated"] != marked or [w, h] != [info["width"], info["height"]]:
            raise harness.Failure("incorrect capture metadata")
        images.append((w, h, data))
    plain, marked = images
    sx, sy = w / width, h / height
    field = state["password"]["frame"]
    l, t = field["x"] - x, field["y"] - y
    rect = (math.floor(l*sx), math.floor(t*sy), math.ceil((l+field["width"])*sx), math.ceil((t+field["height"])*sy))
    check(e, PIXELS, LIVE[PIXELS][0], plain[:2] == marked[:2] and all(solid(img, rect) for img in images)
          and all(badge(marked, plain, int((f["x"]-x)*sx), int((f["y"]-y)*sy))
                  for f in (state["button"]["frame"], state["plain"]["frame"])))
    for name in ("plain", "marked"):
        shutil.copyfile(root / (name + ".png"), e.picture_path(name))
    return view


def rejected(result, reason):
    return result["isError"] is True and result["content"][0]["text"] == reason


def covered(state, result):
    frame = state["occluder"]
    point = state["button"]["point"]
    return (state["occluded"] is True and state["buttonPresses"] == 0
            and all(frame[k] <= point[k] < frame[k]+frame[d] for k, d in (("x", "width"), ("y", "height")))
            and rejected(result, "Target unavailable"))


def denied(state, pending, result):
    return (pending is True and state["buttonPresses"] == 0 and not state["menuPressed"]
            and rejected(result, "Physical approval required"))


def live(e, session, directory, probe, token, suffix):
    harness.require_desktop_permit()
    wield = harness.Wield(session["socket"])
    root = Path(session["directory"])

    def state():
        return harness.read_json(root / "fixture.json")

    initial = harness.wait_for("front fixture", lambda: state() if state()["active"] else None)
    pid = initial["pid"]
    with Client(dict(os.environ, WIELD_VERIFY_MCP=suffix, WIELD_MCP_TOKEN=token)) as client:
        client.initialize()
        view = pixels(e, client, initial, root)
        x, y, width, height = view["bounds"]

        def normalized(name):
            pos = initial[name]["point"]
            return {"x": (pos["x"] - x) / width, "y": (pos["y"] - y) / height}

        button = initial["button"]["point"]
        point = normalized("button")
        flag = root / "occlude"
        flag.touch()
        try:
            harness.wait_for("cover", lambda: state()["occluded"])
            result = client.tool("click_point", **point)
            check(e, OCCLUSION, "F29 floating window blocks click_point", covered(state(), result))
        finally:
            flag.unlink()
        harness.wait_for("uncover", lambda: not state()["occluded"])
        for group, target in ((OCCLUSION, point), (GATE, normalized("canvas"))):
            client.look(ocr="never")
            client.send("tools/call", {"name": "click_point", "arguments": target})

            def challenge():
                client.require_pending()
                reply = probe.send("approval")
                return reply if "once" in reply else None

            answer = harness.wait_for("approval panel", challenge, timeout=5)
            pending = answer["pending"] and answer["once"] == (group == GATE)
            result = client.reply()["result"]
            check(e, group, LIVE[group][0], denied(state(), pending, result))
    audit = [json.loads(line) for line in (directory / "audit.jsonl").read_text().splitlines()]
    verdicts = [row["verdict"] for row in audit if row["action_kind"] == "click_point"]
    check(e, GATE, "F30 no writes dispatched", verdicts == ["denied"] * 3)
    result = probe.send("voice")
    check(e, VOICE, "F16–F17 preview rejects Return, AXPress and posted click then Esc cancels",
          all(result.get(k) is True for k in ("pending", "escape", "layout")) and state()["window"] == initial["window"])
    actions = wield.send("verify-grounding", pid=pid, **initial["password"]["point"])
    harness.wait_for("fixture menu and restore", lambda: state()["menuPressed"] and state()["window"] == initial["window"])
    check(e, VOICE, "F15 left half, restore and menu Fixture Marker",
          all(actions.get(k) is True for k in ("voiceMenu", "menu", "tile", "restore")))
    try:
        guide = wield.send("verify-guide-overlay", pid=pid, **button)
        if not state()["active"] or not guide["visible"] or not guide["passive"]:
            raise harness.Failure("Guide took focus or missed the fixture button")
        if wield.state()["frontmostApp"] != app.FIXTURE:
            raise harness.Failure("fixture lost focus")
        wield.click(**button)
        harness.wait_for("click through Guide", lambda: state()["buttonPresses"] == 1)
        check(e, VOICE, LIVE[VOICE][0], state()["active"] and not (root / "fixture.json.secure-read").exists())
    finally:
        wield.send("verify-guide-stop")


def indicator(rows, title, granted):
    for label, y in rows:
        if label != title:
            continue
        for text, pos in rows:
            if abs(float(y) - float(pos)) > 0.015:
                continue
            value = text.strip(" ….")
            # Vision can read the green checkmark as a bullet.
            on = value.endswith("On") and not any(c.isalnum() for c in value[:-2])
            if (granted and on) or (not granted and value == "Turn On"):
                return True
    return False


def dark_toolbar(e, root, result):
    for source, key in (("live", "darkLive"), ("offscreen", "darkOffscreen")):
        picture = root / f"Agents-dark-{source}.png"
        present = picture.is_file() and picture.stat().st_size > 0
        if present:
            shutil.copyfile(picture, e.picture_path(picture.stem))
        visible = result.get(key) is True
        e.check(SETTINGS, f"F02 {source} dark toolbar shows Agents", present and visible,
                True, visible if present else "missing image")


def run(e):
    headless = harness.headless()
    with harness.take_desktop():
        app.about(e)
        app.voice_integration(e)
        app.voice_overlay(e)
    suffix = str(uuid.uuid4())
    directory = mcp.ROOT / ("v-" + suffix[:12])
    directory.mkdir(mode=0o700, parents=True)
    token = secrets.token_hex(16)
    try:
        (directory / "desktop-probe").touch()
        if not headless:
            mcp.private(directory / "agents.json", json.dumps([{
                "id": "desktop", "apps": [mcp.APP], "read_only": False,
                "token_hash": hashlib.sha256(token.encode()).hexdigest(),
            }]))
            os.environ["WIELD_VERIFY_MCP_LIVE"] = "1"
        try:
            session, lock = harness.up(mcp=suffix)
        finally:
            os.environ.pop("WIELD_VERIFY_MCP_LIVE", None)
        with lock:
            try:
                root = Path(session["directory"])
                probe = harness.Wield(str(root / "desktop.sock"))
                wield = harness.Wield(session["socket"])
                state = wield.state()
                info = plistlib.loads((harness.WIELD_APP / "Contents/Info.plist").read_bytes())
                check(e, SETTINGS, "F01 About version matches bundle",
                      state["version"] == info["CFBundleShortVersionString"] and "About Wield" in state["appMenu"])
                with app.Watch(app.Run(e, session)) if headless else nullcontext() as watch:
                    result = probe.send("settings")
                tabs = {"General": "Permissions", "Voice": "Voice shortcut", "Agents": "Custom MCP agent",
                        "Activity": "Save activity on this Mac"}
                rows = {}
                for tab in tabs:
                    rows[tab] = harness.read_json(root / (tab + ".png.json"))
                    shutil.copyfile(root / (tab + ".png"), e.picture_path(tab))
                # Keep the normalized Vision positions with the General screenshot for F03.
                shutil.copyfile(root / "General.png.json", e.directory / "General.png.json")
                if not headless:
                    dark_toolbar(e, root, result)
                rendered = {t for t in tabs if result[t] and tabs[t] in [text for text, _ in rows[t]]}
                check(e, SETTINGS, "F02 General, Voice and Agents render",
                      {"General", "Voice", "Agents"} <= rendered)
                check(e, SETTINGS, "F02 Activity renders", "Activity" in rendered)
                check(e, SETTINGS, "F03 Accessibility and Screen Recording indicators",
                      indicator(rows["General"], "Accessibility", state["accessibility"])
                      and indicator(rows["General"], "Screen Recording", state["screenRecording"]))
                saved = harness.read_json(root / "profile/connections.json")
                entry = saved["connections"][-1]
                check(e, SETTINGS, "F04 connection added, edited, selected and reloaded",
                      result["persist"] and saved["selectedID"] == entry["id"] and entry["name"] == "Regression"
                      and entry["kind"]["command"] == {"command": "echo fixture", "format": "text"})
                for bundle in SENSITIVE:
                    check(e, "voice_refusal", "F17 refuses " + bundle, result.get(bundle) is True)
                if headless:
                    fixture = harness.read_json(root / "fixture.json")
                    after = wield.state()
                    check(e, "isolation", "no activation, visible windows or pointer change",
                          watch.samples > 0 and not watch.seen and not fixture["active"] and not fixture["timesResignedActive"] and
                          all(not s["active"] and not s["windowsInView"] for s in (state, after))
                          and state["pointer"] == after["pointer"])
                    for group, (label, reason) in LIVE.items():
                        e.blocked(group, label, "Headless. " + reason + ". Run on the GitHub Mac.")
                else:
                    live(e, session, directory, probe, token, suffix)
                    logs = [root / "wield.out", root / "wield.err", directory / "audit.jsonl"]
                    check(e, GATE, "credential absent from logs and evidence",
                          all(token.encode() not in path.read_bytes() for path in logs)
                          and token not in json.dumps(e.checks))
            finally:
                harness.down()
    finally:
        shutil.rmtree(directory)


def status(checks, strict):
    if not checks or any(c["result"] not in ("PASS", "BLOCKED") for c in checks):
        return 1
    blocked = [(c["scenario"], c["check"]) for c in checks if c["result"] == "BLOCKED"]
    if strict and blocked:
        return 1
    if any(group not in LIVE or label != LIVE[group][0] for group, label in blocked):
        return 2
    return 0


def main():
    evidence = harness.Evidence("desktop-regression")
    try:
        run(evidence)
    except Exception as exc:
        evidence.check("suite", "completed all checks", False, "no error", f"{type(exc).__name__}: {exc}")
    strict = not harness.headless() or os.getenv("CI") == "true" or os.getenv("STRICT_CI") == "1"
    for group, (label, _) in LIVE.items():
        if not any(row["scenario"] == group and row["check"] == label for row in evidence.checks):
            evidence.check(group, label, False, "evidence", "missing")
    code = status(evidence.checks, strict)
    if strict and evidence.count("BLOCKED"):
        evidence.check("suite", "all desktop checks executed", False, 0, evidence.count("BLOCKED"))
    evidence.write()
    return code


if __name__ == "__main__":
    sys.exit(main())
