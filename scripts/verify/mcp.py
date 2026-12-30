#!/usr/bin/env python3
"""Headless MCP transport, policy and fixture verification."""
import base64
import hashlib
import json
import os
from pathlib import Path
import secrets
import shutil
import signal
import socket
import stat
import subprocess
import sys
import time
import uuid

import harness
from mcp_client import CLI, INITIALIZE, Client, request


APP = "com.airshiplabs.wield.fixture"
ROOT = Path.home() / "Library/Application Support/Wield"


def check(evidence, label, ok):
    if not evidence.check("mcp", label, ok, True, ok):
        raise harness.Failure(label)


def private(path, content):
    with os.fdopen(os.open(path, os.O_CREAT | os.O_EXCL | os.O_WRONLY, 0o600), "w") as f:
        f.write(content)


def dropped(path, data):
    with socket.socket(socket.AF_UNIX) as conn:
        conn.settimeout(2)
        conn.connect(str(path))
        try:
            conn.sendall(data)
            return not conn.recv(1)
        except (BrokenPipeError, ConnectionResetError):
            return True


def error(result, reason):
    return result["isError"] and reason in result["content"][0]["text"]


def check_visual(e, reader, env, directory, frames):
    window = reader.look(ocr="never")
    denied = directory / "no-pixels"
    denied.touch()
    try:
        check(e, "screen permission required", error(reader.tool("screenshot"), "Screen Recording")
              and error(reader.tool("look", ocr="always"), "Screen Recording"))
        check(e, "auto still returns AX", "ocr" not in reader.look(ocr="auto"))
    finally:
        denied.unlink()
    check(e, "OCR policy", "ocr" not in window and "ocr" not in reader.look()
          and "forest" in json.dumps(reader.look(ocr="always")["ocr"]).lower()
          and "ocr" not in reader.look(max_elements=1))
    reader.look()
    images = []
    for marked in (False, True):
        result = reader.tool("screenshot", annotated=marked)
        if result["isError"]:
            raise harness.Failure(result["content"][0]["text"])
        text, image = result["content"]
        png = base64.b64decode(image["data"], validate=True)
        check(e, "bounded PNG with fenced metadata", image["type"] == "image" and image["mimeType"] == "image/png"
              and png.startswith(b"\x89PNG\r\n\x1a\n") and len(png) <= 2 << 20
              and "<pointed_content>" in text["text"] and "</pointed_content>" in text["text"])
        e.picture_path("marked" if marked else "plain").write_bytes(png)
        images.append(png)
    check(e, "annotations change the image", images[0] != images[1])
    check(e, "read-only refuses menu and points", error(reader.tool("menu", query="Marker"), "read-only")
          and error(reader.tool("click_point", x=0, y=0), "read-only"))
    state = harness.read_json(frames)
    x, y, width, height = window["bounds"]

    def point(name):
        pos = state[name]["point"]
        return {"x": (pos["x"] - x) / width, "y": (pos["y"] - y) / height}

    with Client(env) as client:
        client.initialize()
        client.look()
        check(e, "point refuses password", error(client.tool("click_point", **point("password")), "secure-field"))
        client.look()
        (directory / "allow-session").touch()
        blank = client.tool("batch", steps=[{"tool": "click_point", **point("canvas")}])
        check(e, "blank point stops approved session", error(blank, "requiring approval"))
        client.look()
        check(e, "blank point needs hardware", error(client.tool("click_point", **point("canvas")), "Physical approval"))
        client.look()
        ordinary = directory / "allow-ordinary"
        ordinary.touch()
        named = client.tool("click_point", **point("button"))
        check(e, "named point consumes ordinary approval and headless mode blocks posting",
              not ordinary.exists() and error(named, "Step unconfirmed")
              and harness.read_json(frames)["buttonPresses"] == 0)
        client.look()
        matches = client.tool("menu", query="marker")
        check(e, "ambiguous menu paths", error(matches, "Tools > First Marker")
              and error(matches, "Tools > Fixture Marker"))
        client.look()
        (directory / "allow-session").touch()
        risky = client.tool("batch", steps=[{"tool": "menu", "path": "Tools > Empty Trash"}])
        check(e, "menu stops approved session", error(risky, "requiring approval")
              and not harness.read_json(frames)["menuPressed"])
        client.look()
        check(e, "menu shortcut needs hardware", error(client.tool("menu", query="⌘K"), "Physical approval"))
        client.look()
        (directory / "allow-once").touch()
        answer = client.tool("menu", path="Tools > Fixture Marker")
        check(e, "one approval invokes a closed menu item", not answer["isError"]
              and harness.wait_for("menu action", lambda: harness.read_json(frames)["menuPressed"], timeout=3))


def check_drift(e, env, directory, frames):
    with Client(env) as client:
        client.initialize()
        client.look()
        hold = directory / "hold-approval"
        hold.touch()
        (directory / "allow-ordinary").touch()
        client.send("tools/call", {"name": "click", "arguments": {"label": "Show details"}})
        try:
            harness.wait_for("approval", (directory / "hold-approval.started").exists, timeout=3)
            os.kill(harness.read_json(frames)["pid"], signal.SIGUSR1)
            harness.wait_for("fixture change", lambda: harness.read_json(frames)["secure"], timeout=3)
        finally:
            hold.unlink()
        check(e, "duplicate during approval prevents click", error(client.reply()["result"], "Target changed during approval")
              and harness.read_json(frames)["details"])
        ids = [str(c["id"]) for c in client.look()["elements"] if c["label"] == "Show details"]
        check(e, "ambiguous label lists both IDs", len(ids) == 2 and
              error(client.tool("click", label="Show details"), "Matching control IDs: " + ", ".join(ids)))

        controls = client.look()["elements"]
        checkbox = next(c for c in controls if c["kind"] == "checkBox" and c["label"] == "Show details")
        (directory / "allow-once").touch()
        answer = client.tool("click", id=checkbox["id"])
        check(e, "explicit ID selects only the requested duplicate", checkbox["registered"]
              and not answer["isError"] and not harness.read_json(frames)["details"])

        os.kill(harness.read_json(frames)["pid"], signal.SIGUSR1)
        harness.wait_for("canvas only", lambda: harness.read_json(frames)["canvasOnly"], timeout=3)
        sparse = client.look()
        check(e, "canvas AX scan is complete", not sparse["truncated"])
        check(e, "canvas retains window buttons", sum(c["kind"] == "button" for c in sparse["elements"]) >= 3)
        check(e, "title bar buttons do not suppress automatic OCR", "ocr" in sparse)
        text = " ".join(token["text"] for token in sparse["ocr"]).lower()
        check(e, "automatic OCR reads painted text", "forest" in text)
        check(e, "automatic OCR excludes both secure fields",
              sum(c["isSecure"] for c in sparse["elements"]) == 2 and "visible before" not in text
              and "fixture sample" not in text)


def check_grants(e, env, frames, directory, click, button, field):
    with Client(env) as first, Client(env) as second:
        first.initialize()
        second.initialize()
        original = first.look()
        denied = first.tool("batch", steps=[click])
        check(e, "look grants no writes", denied["isError"] and "Session approval required"
              in denied["content"][0]["text"] and not harness.read_json(frames)["details"])
        (directory / "allow-session").touch()
        check(e, "explicit fixture approval", not first.tool("batch", steps=[click], look_after=True)["isError"]
              and harness.read_json(frames)["details"])
        first.look()
        check(e, "same window retains approval", not first.tool("batch", steps=[click])["isError"]
              and not harness.read_json(frames)["details"])

        second.look()
        submit = second.tool("type", id=field, text="Sample", replace=True, submit=True)
        check(e, "unfocused submit refused before writing", submit["isError"] and "Focus required"
              in submit["content"][0]["text"] and harness.read_json(frames)["subject"] == "Draft subject")
        second.look()
        (directory / "allow-session").touch()
        audit = directory / "audit.jsonl"
        start = len(audit.read_text().splitlines())
        resize = second.tool("batch", steps=[{"tool": "click", "id": button}])
        check(e, "button press completed once", not resize["isError"] and "click: done"
              in resize["content"][0]["text"])
        records = [json.loads(line) for line in audit.read_text().splitlines()[start:]]
        check(e, "one decision for resize", len(records) == 1 and records[0]["verdict"] == "auto"
              and records[0]["action_kind"] == "click")
        harness.wait_for("fixture resize", lambda: harness.read_json(frames)["resized"], timeout=3)
        refreshed = first.look()
        refused = first.tool("batch", steps=[click])
        check(e, "changed bounds revoke prior approval", refreshed["bounds"] != original["bounds"]
              and refused["isError"] and "Session approval required" in refused["content"][0]["text"]
              and not harness.read_json(frames)["details"])


def fixture(e, session, directory, writer, reader):
    frames = Path(session["directory"]) / "fixture.json"
    if not harness.Wield(session["socket"]).state()["accessibility"]:
        e.blocked("mcp", "AX look and writes", "Accessibility is off for WieldVerify")
        return
    check_visual(e, reader, writer.env, directory, frames)
    window = writer.look()
    controls = window["elements"]
    check(e, "front app and bounds", window["app"] == APP and len(window["bounds"]) == 4)
    protected = [c for c in controls if c["isSecure"] and c["kind"] == "textField"]
    check(e, "secure fields redacted", bool(protected) and all(
        not c["registered"] and not c["label"] for c in protected))
    check(e, "secure control refused", writer.tool("type", id=protected[0]["id"], text="Sample")["isError"])
    writer.look()
    check(e, "unregistered control refused", writer.tool("click", id=99)["isError"])
    writer.look()
    (directory / "allow-session").touch()
    check(e, "Return stops a batch", writer.tool("batch", steps=[{"tool": "press", "key": "return"}])["isError"])
    writer.look()

    def control(kind, label):
        matches = [c["id"] for c in controls if c["kind"] == kind and c["label"] == label and c["registered"]]
        if len(matches) != 1:
            raise harness.Failure(f"Expected one registered fixture {kind}, found {len(matches)}, truncated={window['truncated']}")
        return matches[0]

    field = control("textField", "Subject")
    popup = control("popUpButton", "Blue")
    click = {"tool": "click", "id": control("checkBox", "Show details")}
    check_grants(e, writer.env, frames, directory, click, control("button", "Fixture Button"), field)
    writer.look()
    sample = "MCP fixture " + secrets.token_hex(6)
    steps = [{"tool": "type", "text": sample, "replace": True, "id": field},
             {"tool": "select", "id": popup, "option": "Green"}, click]
    (directory / "allow-session").touch()
    answer = writer.tool("batch", steps=steps, look_after=True)
    if answer["isError"]:
        raise harness.Failure("Fixture batch stopped: " + answer["content"][0]["text"])
    check(e, "three steps and fresh look", not answer["isError"]
          and "<pointed_content>" in answer["content"][0]["text"])
    state = harness.read_json(frames)
    check(e, "fixture changed", state["subject"] == sample and state["plain"]["text"] == "Ordinary field"
          and state["choice"] == "Green" and state["details"])
    writer.look()
    hold = directory / "hold"
    hold.touch()
    writer.send("tools/call", {"name": "batch", "arguments": {"steps": [click, click]}})
    harness.wait_for("first checkbox change", lambda: not harness.read_json(frames)["details"], timeout=3)
    try:
        busy = reader.tool("look")
        check(e, "second agent is busy", busy["isError"] and "busy: app=" in busy["content"][0]["text"])
        (directory / "switch").touch()
    finally:
        hold.unlink()
    stopped = writer.reply()["result"]
    check(e, "app switch preserves first result and aborts second", stopped["isError"]
          and "click: done\nApp changed" in stopped["content"][0]["text"] and not harness.read_json(frames)["details"])
    (directory / "switch").unlink()
    writer.look()
    (directory / "allow-session").touch()
    (directory / "input").touch()
    paused = writer.tool("batch", steps=[click, click])
    check(e, "input pauses before step two", paused["isError"] and "Paused by user input"
          in paused["content"][0]["text"] and harness.read_json(frames)["details"])
    check_drift(e, writer.env, directory, frames)
    audit = (directory / "audit.jsonl").read_text()
    check(e, "typed text and secure probe absent", sample not in audit and "Wield fixture sample" not in audit
          and "Wield fixture sample" not in json.dumps(window)
          and not frames.with_suffix(".json.secure-read").exists())


def run(e):
    if not harness.headless():
        raise harness.Failure("MCP fixture requires a headless session")
    suffix = str(uuid.uuid4())
    directory = ROOT / ("v-" + suffix[:12])
    directory.mkdir(mode=0o700, parents=True)
    try:
        token, second = secrets.token_hex(16), secrets.token_hex(16)
        env = dict(os.environ, WIELD_VERIFY_MCP=suffix, WIELD_MCP_TOKEN=token)
        start = time.monotonic()
        offline = subprocess.run(CLI, env=env, input=request("initialize", INITIALIZE),
                                 stdout=subprocess.PIPE, timeout=1, check=True)
        elapsed = time.monotonic() - start
        reply = json.loads(offline.stdout)
        e.facts.append(("Offline response", "%.3f seconds" % elapsed))
        check(e, "offline error in under one second", elapsed < 1 and "error" in reply
              and reply["id"] == 1 and reply["jsonrpc"] == "2.0")
        path = directory / "mcp.sock"
        with socket.socket(socket.AF_UNIX) as stale:
            stale.bind(str(path))
        path.chmod(0o700)
        foreign = directory / "mcp.sock.foreign"
        foreign.touch()
        original = path.stat().st_ino
        _, first_lock = harness.up(mcp=suffix)
        try:
            check(e, "injected foreign owner keeps stale socket", path.stat().st_ino == original
                  and stat.S_IMODE(path.stat().st_mode) != 0o600)
        finally:
            harness.down()
            first_lock.close()
        foreign.unlink()
        config = directory / "agents.json"
        agents = [{"id": name, "token_hash": hashlib.sha256(value.encode()).hexdigest(), "apps": [APP]}
                  for name, value in [("reader", token), ("writer", second)]]
        agents[1]["read_only"] = False
        private(config, json.dumps(agents))
        token_file = directory / "writer"
        private(token_file, second + "\n")
        file_env = dict(env, WIELD_MCP_TOKEN_FILE=str(token_file))
        del file_env["WIELD_MCP_TOKEN"]
        session, lock = harness.up(mcp=suffix)
        try:
            check(e, "owner-only directory and socket", stat.S_IMODE(directory.stat().st_mode) == 0o700
                  and stat.S_IMODE(path.stat().st_mode) == 0o600 and path.is_socket())
            foreign.touch()
            check(e, "injected foreign peer closed", dropped(path, token.encode() + b"\n" + request("ping")))
            foreign.unlink()
            check(e, "empty line closed", dropped(path, b"\n"))
            check(e, "overlong request closed", dropped(path, token.encode() + b"\n" + b"x" * (2**20 + 1) + b"\n"))
            check(e, "wrong token closed", dropped(path, secrets.token_hex(16).encode() + b"\n"))
            with Client(env) as reader, Client(file_env) as writer:
                reader.initialize()
                writer.initialize()
                tools = reader.rpc("tools/list")["tools"]
                check(e, "stale socket recovered and ten tools listed", {t["name"] for t in tools} ==
                      {"look", "click", "screenshot", "menu", "click_point", "type", "select", "scroll", "press", "batch"})
                result = reader.tool("click", id=1)
                check(e, "read-only refusal", result["isError"] and result["content"][0]["text"] == "policy: read-only")
                audit = directory / "audit.jsonl"
                check(e, "private denied audit", stat.S_IMODE(audit.stat().st_mode) == 0o600
                      and json.loads(audit.read_text().splitlines()[0])["verdict"] == "denied")
                hold = directory / "hold-look"
                hold.touch()
                writer.send("tools/call", {"name": "look"})
                harness.wait_for("look lock", (directory / "hold-look.started").exists, timeout=3)
                try:
                    busy = reader.tool("look")
                    check(e, "concurrent calls cannot interleave", busy["isError"]
                          and "busy: app=" in busy["content"][0]["text"])
                finally:
                    hold.unlink()
                writer.reply()
                fixture(e, session, directory, writer, reader)
                history = Path(session["directory"]) / "profile" / "Activity"
                check(e, "Activity stays absent without consent", not os.path.lexists(history))
                check(e, "security log remains private", stat.S_IMODE(audit.stat().st_mode) == 0o600)
                control = harness.Wield(session["socket"])
                hook = "verify-activity-recording"
                field = next(c["id"] for c in reader.look()["elements"] if c["registered"] and not c["isSecure"])
                control.send(hook, enable=True)
                harness.wait_for("opt-in", lambda: not control.send(hook)["busy"])
                reader.tool("type", id=field, text="top-secret-body")
                log = history / "activity.jsonl"
                harness.wait_for("Activity record", log.exists)
                rows = [json.loads(line) for line in log.read_text().splitlines()]
                check(e, "only new MCP metadata is recorded", len(rows) == 1 and rows[0]["actionKind"] == "mcp_type"
                      and rows[0]["outcome"] == "denied" and "top-secret-body" not in log.read_text())
                before = audit.read_bytes()
                control.send(hook, enable=False)
                harness.wait_for("purge", lambda: not control.send(hook)["pending"])
                check(e, "disable preserves audit", not history.exists() and audit.read_bytes() == before)
                config.unlink()
                reader.send("ping")
                check(e, "open connection revoked", "error" in reader.reply())
            check(e, "stdout only JSON-RPC and no notification replies",
                  reader.process.returncode == writer.process.returncode == 0)
        finally:
            harness.down()
            lock.close()
    finally:
        shutil.rmtree(directory)


if __name__ == "__main__":
    evidence = harness.Evidence("mcp", ["Physical clicks and key posting", "Foreign user credentials"])
    try:
        run(evidence)
    except Exception as error:
        evidence.check("mcp", "complete run", False, "completed", str(error))
    sys.exit(evidence.write())
