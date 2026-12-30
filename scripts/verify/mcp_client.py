"""JSON-RPC client for the headless Wield verifier."""
import json
import re
import select
import subprocess

import harness


CLI = [harness.WIELD_BINARY, "--mcp"]
INITIALIZE = {"protocolVersion": "2025-06-18", "capabilities": {},
              "clientInfo": {"name": "verify", "version": "1"}}


def request(method, params=None, number=1):
    message = {"jsonrpc": "2.0", "method": method, "params": params or {}}
    if number is not None:
        message["id"] = number
    return json.dumps(message).encode() + b"\n"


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

    def require_pending(self, root):
        if select.select([self.process.stdout], [], [], 0)[0]:
            result = self.reply()["result"]
            for line in (root / "wield.err").read_text(errors="replace").splitlines():
                if re.fullmatch(r"point_stage=[a-zA-Z0-9_= .-]+", line):
                    print(line, flush=True)
            for reason in ("Target unavailable", "secure-field", "Physical approval required", "Window changed or look required"):
                if result["isError"] and result["content"][0]["text"] == reason:
                    raise harness.Failure("Before approval: " + reason)
            raise harness.Failure("Unexpected response before approval")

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

    def look(self, **args):
        result = self.tool("look", **args)
        if result["isError"]:
            raise harness.Failure("look failed")
        text = result["content"][0]["text"]
        body = text.split("<pointed_content>")[1].split("</pointed_content>")[0]
        return json.loads(body)
