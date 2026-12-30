#!/usr/bin/env python3
"""Launch MCP from Settings-generated client configs."""
import base64
from contextlib import ExitStack
import hashlib
import json
import os
from pathlib import Path
import re
import shutil
import signal
import stat
import subprocess
import sys
import tempfile
import time
import traceback
import uuid

import harness
from harness import Failure, read_json, wait_for
from mcp import APP, ROOT, dropped, error
from mcp_client import Client, request

TOKEN = "WIELD_MCP_TOKEN_FILE"
BINARY = harness.SHARED_APP / "Contents/MacOS/WieldVerify"
SEEDS = {
    "claude": (".claude.json", '{"theme":"light","mcpServers":{"other":{"command":"other"}}}\n'),
    "codex": (".codex/config.toml", '# keep\noptions = { enabled = true }\n[mcp_servers.other]\ncommand = "other"\n'),
    "goose": (".config/goose/config.yaml", "# keep\nextensions:\n  other:\n    enabled: true\n"),
    "cursor": (".cursor/mcp.json", '{ // keep\n "mcpServers": {},\n}\n'),
}


def parse(client, text):
    if client == "codex":
        if sys.version_info >= (3, 11):
            import tomllib
            return tomllib.loads(text)["mcp_servers"]["wield"]
        match = re.fullmatch(re.escape(SEEDS["codex"][1]) +
                             r'\n\[mcp_servers\.wield\]\ncommand = (.+)\nargs = (.+)\n'
                             r'env = \{ WIELD_MCP_TOKEN_FILE = (.+) \}\n', text)
    elif client == "goose":
        match = re.fullmatch(
            r'# keep\nextensions:\n  wield:\n    enabled: true\n    type: stdio\n    name: wield\n'
            r'    cmd: (.+)\n    args: (.+)\n    envs:\n      WIELD_MCP_TOKEN_FILE: (.+)\n'
            r'  other:\n    enabled: true\n', text)
    else:
        return json.loads(text)["mcpServers"]["wield"]
    command, args, path = map(json.loads, match.groups())
    return dict(command=command, args=args, env={TOKEN: path})


def launchable(entry, token_file):
    return (entry["command"] == str(BINARY) and entry["args"] == ["--mcp"]
            and entry["env"] == {TOKEN: str(token_file)})


def matches(path, expected):
    return path.read_bytes() == expected


def masked(pixels):
    rgba = pixels[:4]
    return (len(rgba) == 4 and rgba[3] == 255 and all(120 <= c <= 136 for c in rgba[:3])
            and max(rgba[:3]) - min(rgba[:3]) <= 2 and pixels == rgba * (len(pixels) // 4))


def read_only(reply):
    return reply["isError"] is True and reply["content"][0]["text"] == "policy: read-only"


class ConfiguredClient(Client):
    def __init__(self, entry, home, suffix, secrets):
        super().__init__(dict(entry["env"], HOME=str(home), WIELD_VERIFY_MCP=suffix))
        self.argv = [entry["command"], *entry["args"]]
        self.secrets = secrets

    def __enter__(self):
        self.process = subprocess.Popen(self.argv, env=self.env, stdin=subprocess.PIPE,
                                        stdout=subprocess.PIPE, stderr=subprocess.PIPE)
        return self

    def reply(self):
        response = super().reply()
        if any(token in json.dumps(response) for token in self.secrets):
            raise Failure("Credential in CLI response")
        return response

    def __exit__(self, *exc):
        super().__exit__(*exc)
        if self.process.stderr.read():
            raise Failure("Unexpected CLI stderr")

    def closed(self, pending=False):
        if not pending:
            self.send("ping")
        return self.reply()["error"]["message"] == "Connection closed" and self.process.wait(2) == 0


def visual(check, client, state, root, send, evidence):
    def scan():
        view = client.look(max_elements=250)
        protected = [c for c in view["elements"] if c["isSecure"]]
        check("F26", "secure field redacted", view["app"] == APP and "fixture sample" not in json.dumps(view)
              and all(not (c["registered"] or c["label"] or c.get("value")) for c in protected))
        if not view["truncated"]:
            check("F26", "one protected text field", sum(c["kind"] == "textField" for c in protected) == 1)
            return view

    window = wait_for("complete fixture scan", scan, timeout=3)
    x, y, w, h = window["bounds"]
    field = state["password"]["frame"]
    left, top = field["x"] - x, field["y"] - y
    rect = [left / w, top / h, (left + field["width"]) / w, (top + field["height"]) / h]
    images = []
    for marked, name in [(False, "plain"), (True, "marked")]:
        result = client.tool("screenshot", annotated=marked)
        text, image = result["content"]
        png = base64.b64decode(image["data"], validate=True)
        meta = json.loads(text["text"].split("<pointed_content>")[1].split("</pointed_content>")[0])
        check("F26", name + " fenced PNG", not result["isError"] and image["mimeType"] == "image/png"
              and png.startswith(b"\x89PNG\r\n\x1a\n") and len(png) <= 2 << 20
              and "</pointed_content>" in text["text"] and meta["annotated"] is marked
              and meta["app"] == APP and meta["bounds"] == window["bounds"])
        (root / "lifecycle.png").write_bytes(png)
        pixels = send("agents-pixels", rect=rect)
        check("F26", name + " opaque uniform password mask", masked(base64.b64decode(pixels["rgba"]))
              and all(meta[k] == pixels[k] for k in ("width", "height")))
        evidence.picture_path(name).write_bytes(png)
        images.append(png)
    check("F26", "badges change the PNG", images[0] != images[1])
    words = " ".join(item["text"] for item in client.look(ocr="always")["ocr"]).lower()
    check("F26", "canvas OCR excludes password", "forest trail" in words and "fixture sample" not in words
          and not (root / "fixture.json.secure-read").exists())


def pending(client, directory, target):
    hold = directory / "hold-approval"
    started = directory / "hold-approval.started"
    started.unlink(missing_ok=True)
    hold.touch()
    client.send("tools/call", dict(name="click", arguments=target))
    wait_for("pending click", started.exists, timeout=3)
    return hold


def writes(check, client, frames, directory):
    def state():
        return read_json(frames)

    view = client.look()

    def control(label):
        found, = [c["id"] for c in view["elements"] if c["label"] == label and c["registered"]]
        return found

    def point(name):
        p = state()[name]["point"]
        x, y, w, h = view["bounds"]
        return dict(x=(p["x"] - x) / w, y=(p["y"] - y) / h)

    sample = "Lifecycle subject"
    steps = [dict(tool="type", id=control("Subject"), text=sample, replace=True),
             dict(tool="select", id=control("Blue"), option="Green"),
             dict(tool="click", id=control("Show details"))]
    (directory / "allow-session").touch()
    result = client.tool("batch", steps=steps, look_after=True)
    after = state()
    check("F28", "type, select, click and look after batch", not result["isError"]
          and "<pointed_content>" in result["content"][0]["text"] and after["subject"] == sample
          and after["choice"] == "Green" and after["details"] and sample not in (directory / "audit.jsonl").read_text())
    client.look()
    check("F28", "secure point refused", error(client.tool("click_point", **point("password")), "secure-field"))
    client.look()
    (directory / "allow-session").touch()
    step = dict(tool="click_point", **point("canvas"))
    check("F28", "blank point stops batch", error(client.tool("batch", steps=[step]), "requiring approval"))
    client.look()
    check("F28", "blank point needs approval", error(client.tool("click_point", **point("canvas")), "Physical approval"))
    client.look()
    paths = client.tool("menu", query="marker")
    check("F28", "ambiguous menu", error(paths, "Tools > First Marker") and error(paths, "Tools > Fixture Marker")
          and not state()["menuPressed"])
    client.look()
    (directory / "allow-once").touch()
    check("F28", "approved menu", not client.tool("menu", path="Tools > Fixture Marker")["isError"]
          and wait_for("menu", lambda: state()["menuPressed"], timeout=3))
    client.look()
    hold = pending(client, directory, dict(label="Show details"))
    os.kill(state()["pid"], signal.SIGUSR1)
    wait_for("duplicate label", lambda: state()["secure"], timeout=3)
    (directory / "allow-ordinary").touch()
    hold.unlink()
    check("F28", "target drift aborts click", error(client.reply()["result"], "Target changed during approval")
          and state()["details"] and not state()["buttonPresses"])
    checkbox, = [c for c in client.look()["elements"] if c["kind"] == "checkBox" and c["label"] == "Show details"]
    return pending(client, directory, dict(id=checkbox["id"]))


def lifecycle(e, stack, session, home, directory, suffix):
    root = Path(session["directory"])
    frames = root / "fixture.json"
    audit = directory / "audit.jsonl"
    send = harness.Wield(session["socket"]).send
    secrets = []
    clients, files, tokens = {}, {}, {}

    def check(feature, label, ok):
        if not e.check(feature, label, ok, True, bool(ok)):
            raise Failure(label)

    def passive():
        return all(matches(files[k], original.encode()) for k, (_, original) in SEEDS.items())

    for key, (path, original) in SEEDS.items():
        files[key] = home / path
        files[key].parent.mkdir(parents=True, exist_ok=True)
        files[key].write_bytes(original.encode())
    start = send("agents-init", home=home.name)
    check("F19", "passive discovery", start["installed"] == sorted(files) and not start["agentsCount"]
          and passive() and not (home / ".wield-mcp").exists() and not (directory / "agents.json").exists())
    apps = send("agents-apps")["applicationIDs"]
    check("F20", "exclude sensitive IDs and localized aliases", sorted(apps) == sorted([APP, "com.apple.TextEdit"]))

    def launch(key, entry):
        client = stack.enter_context(ConfiguredClient(entry, home, suffix, secrets))
        client.initialize()
        clients[key] = client
        status = send("agents-status", client=key)
        check("F22", key + " handshake", status["connected"] and status["status"] == "Connected")
        return client

    def connect(key):
        manual = key in ("cursor", "custom")
        info = send("agents-connect", client=key)
        text = info["snippet"] if manual else files[key].read_text()
        entry = parse(key, text)
        digest = info["tokenHash"]
        if not re.fullmatch("[0-9a-f]{64}", digest):
            raise Failure("Invalid token hash")
        path = home / ".wield-mcp" / (digest + (".manual" if manual else ".managed"))
        check("F21", key + " command and private token file", launchable(entry, path)
              and path.resolve().parent == home.resolve() / ".wield-mcp" and not path.is_symlink()
              and stat.S_IMODE(path.stat().st_mode) == 0o600)
        token = path.read_text()
        secrets.append(token)
        tokens[key] = path, token
        check("F21", key + " default access", info["readOnly"] and not info["apps"]
              and info["agentId"] == ("test-agent" if key == "custom" else key)
              and hashlib.sha256(token.encode()).hexdigest() == digest
              and token not in text + json.dumps(info) and (not manual or passive()))
        timeout = send("agents-status", client=key, offsetSeconds=61, retry=True)
        check("F22", key + " restart, timeout and retry", info["status"] == "Restart required"
              and not info["connected"] and timeout["status"] == "Needs attention"
              and "Restart your client" in timeout["notice"])
        if manual:
            return
        client = launch(key, entry)
        denied = client.tool("look")
        last = json.loads(audit.read_text().splitlines()[-1])
        check("F21", key + " no screen access", error(denied, "policy: app")
              and last["agent_id"] == key and last["action_kind"] == "look" and last["verdict"] == "denied")

    def upgrade(read_only):
        info = send("agents-update", client="claude", readOnly=read_only)
        entry = parse("claude", files["claude"].read_text())
        check("F23", "restart after " + ("allowlisting" if read_only else "write upgrade"),
              info["readOnly"] is read_only and info["apps"] == [APP] and not info["connected"]
              and info["status"] == "Restart required" and clients["claude"].closed()
              and launchable(entry, tokens["claude"][0]))
        return launch("claude", entry)

    def disconnect(key, hold=None, edited=False):
        path, token = tokens.pop(key)
        started = time.monotonic()
        reply = send("agents-disconnect", client=key)
        if hold:
            (directory / "allow-once").touch()
            hold.unlink()
        if key in clients:
            check("F24", key + " live socket closed", clients.pop(key).closed(hold is not None)
                  and time.monotonic() - started < 2)
        status = send("agents-status", client=key)
        check("F24", key + " registration and credential revoked", not reply["connected"]
              and "agentId" not in status and status["agentsCount"] == len(tokens) and not path.exists()
              and dropped(directory / "mcp.sock", token.encode() + b"\n" + request("ping")))
        check("F24", key + " cleanup notice", reply["notice"].startswith("Access revoked.")
              and ("Cleanup incomplete" in reply["notice"]) == edited)

    for key in ("custom", "cursor", "claude", "codex", "goose"):
        connect(key)
    ax = send("state")["accessibility"]
    client = upgrade(True)
    if ax:
        visual(check, client, read_json(frames), root, send, e)
    else:
        for feature in ("F26", "F28"):
            e.blocked(feature, "fixture", "Accessibility is off for WieldVerify")
    for tool, args in [("click", dict(id=1)), ("type", dict(text="test")), ("click_point", dict(x=0, y=0)),
                       ("menu", dict(query="marker"))]:
        check("F27", tool + " denied", read_only(client.tool(tool, **args)))
    client = upgrade(False)
    hold = writes(check, client, frames, directory) if ax else None
    disconnect("claude", hold)
    for key in ("codex", "goose", "cursor", "custom"):
        disconnect(key)
    check("F24", "restore all four configs byte for byte", passive())
    connect("claude")
    path = files["claude"]
    edited = path.read_bytes().replace(b"--mcp", b"--edited")
    path.write_bytes(edited)
    disconnect("claude", edited=True)
    check("F24", "preserve user edit", matches(path, edited))
    state = read_json(frames)
    if hold:
        check("F24", "pending approval cannot mutate", state["details"] and not state["buttonPresses"])
    check("F24", "headless", not state["active"] and not state["timesResignedActive"] and not send("state")["windowsInView"])
    logs = [audit, directory / "agents.json", root / "wield.out", root / "wield.err"]
    check("F24", "credentials absent from logs and store",
          all(token.encode() not in file.read_bytes() for file in logs for token in secrets))


def run(e):
    os.environ.pop("WIELD_TAKE_DESKTOP", None)
    suffix = str(uuid.uuid4())
    directory = ROOT / ("v-" + suffix[:12])
    directory.mkdir(mode=0o700, parents=True)
    with ExitStack() as stack:
        stack.callback(shutil.rmtree, directory)
        session, lock = harness.up(mcp=suffix)
        stack.callback(lock.close)
        stack.callback(harness.down)
        home = stack.enter_context(tempfile.TemporaryDirectory(dir=session["directory"], prefix="clients-"))
        lifecycle(e, stack, session, Path(home), directory, suffix)


if __name__ == "__main__":
    evidence = harness.Evidence("mcp-lifecycle", ["Live screen capture and hardware approval"])
    try:
        run(evidence)
    except Exception as exc:
        context = str([line for _, line in traceback.walk_tb(exc.__traceback__)])
        evidence.check("lifecycle", context, False, "completed", type(exc).__name__)
    sys.exit(evidence.write())
