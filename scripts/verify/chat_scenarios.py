"""Launch and connection checks against the fixture and stub models."""

import json
import plistlib
from pathlib import Path

import harness
from point_scenarios import drag_region
from app_session import GAP, adjacent, cdhash, screen_blocks, show


def launch(run):
    state = run.wield.state()
    source = plistlib.loads((harness.ROOT / "Resources/Info.plist").read_bytes())
    run.e.check(
        "launch", "About Wield and Check for Updates appear with updates disabled in the verifier",
        {"About Wield", "Check for Updates…"}.issubset(state["appMenu"]) and not state["updatesEnabled"]
        and state["version"] == source["CFBundleShortVersionString"],
        "About, manual check and version " + source["CFBundleShortVersionString"],
        [state["appMenu"], state["updatesEnabled"], state["version"]],
    )
    run.e.check("launch", "the hooked app never starts Sparkle", state["updaterStarted"] is False,
                False, state["updaterStarted"])
    running = harness.process_name(run.session["pids"]["WieldVerify"])
    shared, built = cdhash(harness.SHARED_APP), cdhash(harness.WIELD_APP)
    run.e.check(
        "launch", "Wield runs this checkout's build from the path every checkout shares",
        running.startswith(str(harness.SHARED_APP)) and shared == built != "unsigned",
        "a process under %s with CDHash %s" % (harness.SHARED_APP, built),
        "%s with CDHash %s" % (running, shared),
    )
    expected = [harness.STUB_API, harness.STUB_API_ERROR, harness.STUB_COMMAND, harness.STUB_COMMAND_FAILURE]
    run.e.check("launch", "the profile's connections loaded", state["connections"] == expected, expected, state["connections"])
    run.e.check(
        "launch", "Settings stays closed when a connection exists and Accessibility is on",
        not state["settingsVisible"], "Settings not visible", "Settings visible=%s" % state["settingsVisible"],
    )
    run.e.check(
        "launch", "both shortcuts registered",
        (state["pointShortcut"], state["askShortcut"], state.get("shortcutError")) == ("⌃⌥F18", "⌃⌥F19", None),
        "⌃⌥F18 and ⌃⌥F19, no error",
        "%s and %s, error: %s" % (state["pointShortcut"], state["askShortcut"], state.get("shortcutError")),
    )
    expected_global = 0 if run.headless else 2
    run.e.check(
        "launch", "only desktop runs register the shortcuts with macOS",
        state["globalShortcutCount"] == expected_global, expected_global, state["globalShortcutCount"],
    )
    in_verify, in_app = (harness.keychain_has_stub_key(s) for s in (harness.KEYCHAIN_SERVICE, harness.APP_KEYCHAIN_SERVICE))
    run.e.check(
        "launch", "the stub API key is in the verify Keychain service and not in the app's",
        in_verify and not in_app,
        "an item under %s, none under %s" % (harness.KEYCHAIN_SERVICE, harness.APP_KEYCHAIN_SERVICE),
        "under %s: %s, under %s: %s" % (harness.KEYCHAIN_SERVICE, in_verify, harness.APP_KEYCHAIN_SERVICE, in_app),
    )
    second = harness.run("env", harness.DESKTOP_PERMIT + "=1", harness.SCRIPTS / "with-desktop", "--wait", "0", "true", check=False)
    run.e.check(
        "launch", "another run cannot take the desktop while this session is up",
        second.returncode == 2 and "app.py in %s" % harness.ROOT in second.stderr,
        "exit 2 and a message naming app.py in this checkout",
        "exit %d: %s" % (second.returncode, second.stderr.strip()),
    )
    stub = run.session["pids"][harness.DESKTOP_HOLDER]
    open_files = harness.run("lsof", "-a", "-p", stub, "-Fn", check=False).stdout
    run.e.check(
        "launch", "the stub model holds the desktop lock, so a session outlives session.py up",
        "n%s" % harness.DESKTOP_LOCK in open_files or "n/private%s" % harness.DESKTOP_LOCK in open_files,
        "%s open in process %d" % (harness.DESKTOP_LOCK, stub),
        [line[1:] for line in open_files.splitlines() if "wield" in line],
    )
    run.expect(
        "launch", "both apps start in the background" if run.headless else "the fixture is the frontmost app",
        run.in_front, run.focus_rule, run.front,
    )


def command_connection(run):
    name = "command_connection"
    button = run.text("button")
    run.wield.select_connection(harness.STUB_COMMAND)
    run.point_at(name, "button")
    run.expect(
        name, "hovering the button names it", lambda s: button in s["pointMode"]["chip"],
        'chip with "%s"' % button, lambda s: s["pointMode"].get("chip"),
    )
    run.pick(name, "button")

    question = "Explain this button."
    commands_before = len(run.commands())
    _, state, pieces = run.ask(name, question)
    commands = run.commands()
    if not run.e.check(name, "the command ran", len(commands) == commands_before + 1, "one new run", len(commands) - commands_before):
        return
    number = commands[-1].name.split(".")[0]
    stdin = commands[-1].read_text()
    wanted = [
        "You are Wield", *screen_blocks(button),
        "<conversation>\nUser: %s\n</conversation>" % question, "Reply to the last user message.",
    ]
    run.e.check(
        name, "stdin has both blocks and the conversation",
        all(part in stdin for part in wanted), " / ".join(wanted), stdin,
    )
    reply = "Command stub reply %s: prompt received." % number
    texts = [message["text"] for message in state["panel"]["messages"]]
    run.e.check(name, "the panel shows the command's stdout", texts == [question, reply], [question, reply], texts)
    run.e.check(
        name, "the command's output streams in, piece by piece", pieces >= 2,
        "the reply text seen at 2 or more lengths while arriving", "%d lengths seen" % pieces,
    )
    image_path = (run.directory / "command" / (number + ".image-path.txt")).read_text()
    if run.screen_recording:
        copy = run.directory / "command" / (number + ".image.png")
        samples = json.loads(harness.run(harness.FIXTURE_BINARY, "pixel", copy).stdout) if copy.exists() else {}
        run.e.check(
            name, "$WIELD_IMAGE pointed at a PNG and the prompt names the same file",
            samples.get("width", 0) > 0 and ("saved at " + image_path) in stdin,
            "a readable PNG at $WIELD_IMAGE, and that path in the prompt",
            "$WIELD_IMAGE=%s, PNG %sx%s" % (image_path, samples.get("width"), samples.get("height")),
        )
        deleted, _ = harness.Wield.wait(run.wield, lambda _: not Path(image_path).exists(), 3)
        run.e.check(
            name, "Wield deletes the screenshot file when the command ends", deleted,
            "%s is gone" % image_path, "exists=%s" % Path(image_path).exists(),
        )
    elif not run.headless:
        run.e.blocked(name, "$WIELD_IMAGE points at a PNG", "Screen Recording is off for Wield.")
    run.shot("command-reply")

    run.wield.select_connection(harness.STUB_COMMAND_FAILURE)
    run.wield.type("Fail now.")
    run.wield.key("return")
    failure = "Command exited with status 3: stub command failed on purpose"
    run.expect(
        name, "a command that exits with an error shows its status and stderr",
        lambda s: s["panel"]["error"] == failure and not s["panel"]["streaming"], failure,
        lambda s: s["panel"].get("error"), timeout=8,
    )
    run.shot("command-failure")

    run.wield.select_connection(harness.STUB_API_ERROR)
    run.wield.type("Fail again.")
    run.wield.key("return")
    failure = 'HTTP 500: {"error":{"message":"stub failure on purpose"}}'
    run.expect(
        name, "an API error shows the HTTP status and body",
        lambda s: s["panel"]["error"] == failure and not s["panel"]["streaming"], failure,
        lambda s: s["panel"].get("error"), timeout=8,
    )
    run.shot("api-failure")


def ask_without_pointing(run):
    name = "ask_without_pointing"
    x, y = run.frame("canvas")["x"] + 40, run.point("canvas")[1]
    run.move(x, y)
    run.wield.shortcut("ask")
    state = run.expect(
        name, "the ask shortcut opens a panel with no pointed target",
        lambda s: s["panel"]["open"] and "chipTitle" not in s["panel"] and not s["pointMode"]["active"],
        "panel open, no app in the header, no overlay",
        lambda s: "panel open=%s, header app=%s, overlay active=%s" % (
            s["panel"]["open"], s["panel"].get("chipTitle"), s["pointMode"]["active"]),
    )
    if not state["panel"]["open"]:
        return
    pointer = {"x": x, "y": y, "width": 1, "height": 1}
    run.e.check(
        name, "the panel opens at the pointer", adjacent(state["panel"]["frame"], pointer),
        "left edge at the pointer, %d points above or below %s" % (GAP, show(pointer)), show(state["panel"]["frame"]),
    )
    question = "What is the capital of France?"
    request, state, _ = run.ask(name, question)
    if run.e.check(name, "the stub model received a request", request is not None, "one new request", "none"):
        messages = request["body"]["messages"]
        run.e.check(
            name, "the request has the instructions only: no pointed context and no image",
            "The user pointed at" not in messages[0]["content"] and messages[1]["content"] == question,
            'no "The user pointed at", user content is the plain question',
            "system: %s / user: %s" % (messages[0]["content"][-60:], str(messages[1]["content"])[:80]),
        )
    run.shot("ask-without-pointing")


def cancel(run):
    name = "cancel"

    def active(state):
        return state["pointMode"]["active"]

    def observed(state):
        return "overlay active=%s, panel open=%s" % (state["pointMode"]["active"], state["panel"]["open"])

    run.move(*run.point("label"))
    run.wield.shortcut("point")
    run.expect(name, "the shortcut turns point mode on", active, "overlay active", observed)
    run.wield.shortcut("point")
    run.expect(name, "the same shortcut turns it off", lambda s: not active(s), "overlay gone", observed)
    run.wield.shortcut("point")
    run.expect(name, "and on again", active, "overlay active", observed)
    run.wield.key("escape")
    run.expect(
        name, "Esc cancels point mode without opening a panel",
        lambda s: not active(s) and not s["panel"]["open"], "overlay gone, no panel", observed,
    )


def first_run(run):
    state = run.expect(
        "first_run", "with no connections Wield opens Settings on launch",
        lambda s: s["settingsVisible"] and s["connections"] == [],
        "Settings visible, no connections",
        lambda s: "Settings visible=%s, connections %s" % (s["settingsVisible"], s["connections"]),
    )
    if state["settingsVisible"]:
        run.shot("first-run-settings")


def activity_capture(run):
    name = "activity_capture"
    if not run.headless:
        result = run.wield.send("verify-activity-keyboard")
        for key, check in (("return", "Return cancels disable"), ("escape", "Escape cancels disable"),
                           ("search", "Delete edits only the search field")):
            run.e.check(name, check, result.get(key) is True, True, result.get(key))
        return
    folder = run.directory / "profile" / "Activity"
    log = folder / "activity.jsonl"
    run.e.check(name, "no history from earlier scenarios", not folder.exists(), "absent", folder.exists())
    hook = "verify-activity-recording"

    def rows():
        return [json.loads(line) for line in log.read_text().splitlines()] if log.exists() else []

    def recorded(action):
        return any(row["actionKind"] == action for row in rows())

    run.wield.send(hook, enable=True)
    try:
        harness.wait_for("opt-in", lambda: not run.wield.send(hook)["busy"])
        run.wield.shortcut("ask")
        run.wield.wait(lambda state: state["panel"]["open"])
        run.ask(name, "probe-sec-9941")
        harness.wait_for("ask", lambda: recorded("ask_without_pointing"))
        run.settle()
        before = log.read_bytes()
        run.point_at(name, "password")
        run.pick(name, "password")
        request, _, _ = run.ask(name, "What kind of field is this?")
        run.settle()
        run.wield.send(hook, flush=True)
        run.e.check(name, "asking about a secure field creates no entry",
                    request is not None and log.read_bytes() == before, "unchanged log", len(rows()))
        run.point_at(name, "label")
        run.pick(name, "label")
        run.ask(name, "Explain this label")
        harness.wait_for("point", lambda: recorded("point_ask"))
        run.settle()
        drag_region(run)
        harness.wait_for("region", lambda: recorded("point_region"))
        run.settle()
        run.wield.send("voice-press")
        harness.wait_for("fixture microphone", lambda: run.wield.send("voice-state")["listening"])
        run.wield.send("voice-release")
        run.wield.send("voice-transcript", text="top-secret-body", final=True)
        harness.wait_for("guide", lambda: recorded("voice_guide"))
        run.wield.send("voice-lock")
        text = log.read_text()
        run.e.check(name, "finalized chat and voice metadata only",
                    len(rows()) == 4 and all(s not in text for s in (
                        "probe-sec-9941", "top-secret-body", "Explain this label", "What colour is this?", run.text("label")
                    )),
                    "four metadata rows", len(rows()))
    finally:
        run.wield.send(hook, enable=False)
        harness.wait_for("purge", lambda: not run.wield.send(hook)["pending"])
        run.e.check(name, "turning off removes all history", not folder.exists(), "absent", folder.exists())
