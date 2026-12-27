#!/usr/bin/env python3
"""Headless MCP transport, policy and fixture verification."""
import hashlib
import json
import os
from pathlib import Path
import secrets
import select
import shutil
import socket
import stat
import subprocess
import sys
import time
import uuid

import harness


APP = "com.airshiplabs.wield.fixture"
ROOT = Path.home() / "Library/Application Support/Wield"
CLI = [harness.WIELD_BINARY, "--mcp"]
INITIALIZE = {"protocolVersion": "2025-06-18", "capabilities": {},
              "clientInfo": {"name": "verify", "version": "1"}}


def request(method, params=None, number=1):
    message = {"jsonrpc": "2.0", "method": method, "params": params or {}}
    if number is not None:
        message["id"] = number
    return json.dumps(message).encode() + b"\n"


def check(evidence, label, ok):
    if not evidence.check("mcp", label, ok, True, ok):
        raise harness.Failure(label)


def private(path, content):
    with os.fdopen(os.open(path, os.O_CREAT | os.O_EXCL | os.O_WRONLY, 0o600), "w") as f:
        f.write(content)


class Client:
    def __init__(self, env):
        self.env = env
        self.number = 0

    def __enter__(self):
        self.process = subprocess.Popen(CLI, env=self.env, stdin=subprocess.PIPE, stdout=subprocess.PIPE)
        return self

    def __exit__(self, *_):
        self.process.stdin.close()
        try:
            self.process.wait(timeout=3)
        finally:
            if self.process.poll() is None:
                self.process.kill()
                self.process.wait()
        if self.process.stdout.read() or self.process.returncode:
            raise harness.Failure("Unexpected CLI output or exit status")

    def send(self, method, params=None):
        self.number += 1
        self.process.stdin.write(request(method, params, self.number))
        self.process.stdin.flush()

    def reply(self):
        if not select.select([self.process.stdout], [], [], 8)[0]:
            raise harness.Failure("No response")
        response = json.loads(self.process.stdout.readline())
        if (response.get("id") != self.number or response.get("jsonrpc") != "2.0"
                or ("error" in response) == ("result" in response)):
            raise harness.Failure("Invalid JSON-RPC response")
        return response

    def rpc(self, method, **params):
        self.send(method, params)
        return self.reply()["result"]

    def initialize(self):
        self.rpc("initialize", **INITIALIZE)
        self.process.stdin.write(request("notifications/initialized", number=None))
        self.rpc("ping")

    def tool(self, name, **args):
        return self.rpc("tools/call", name=name, arguments=args)

    def look(self):
        result = self.tool("look", max_elements=250)
        if result["isError"]:
            raise harness.Failure("look failed")
        text = result["content"][0]["text"]
        body = text.split("<pointed_content>")[1].split("</pointed_content>")[0]
        return json.loads(body)


def dropped(path, data):
    with socket.socket(socket.AF_UNIX) as conn:
        conn.settimeout(2)
        conn.connect(str(path))
        try:
            conn.sendall(data)
            return not conn.recv(1)
        except (BrokenPipeError, ConnectionResetError):
            return True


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
                check(e, "stale socket recovered and seven tools listed", {t["name"] for t in tools} ==
                      {"look", "click", "type", "select", "scroll", "press", "batch"})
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
