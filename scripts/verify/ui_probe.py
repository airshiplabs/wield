"""Run fixture views in a separate hooked process below the desktop."""

import hashlib
import json
import re
import os
import shutil
import subprocess

import harness


def headless_ui(evidence, name, checks, flag="--verify-voice-ui"):
    directory = evidence.directory / name
    directory.mkdir()
    run = subprocess.run(
        [harness.WIELD_BINARY, flag, name],
        env={**os.environ, "WIELD_VERIFY_HEADLESS": "0", "WIELD_VERIFY_DIR": str(directory)},
        # Settings now performs 14 separate Vision requests in this process.
        capture_output=True, text=True, timeout=40 if name == "agents_settings" else 20,
    )
    if not evidence.check(name, "the headless UI probe finished", run.returncode == 0, 0, run.returncode):
        return
    data = json.loads(run.stdout)
    for key, label in checks.items():
        scenario = key if name == "voice_integration" and key.startswith("voice_") else name
        evidence.check(scenario, label, data.get(key) is True, True, data.get(key))
    if name == "activity":
        activity_images(evidence, directory, run.stdout + run.stderr)
    elif name == "about":
        expected = {f"about-{mode}-{state}.png" for mode in ("light", "dark") for state in ("check", "available")}
        pictures = {file.name for file in directory.glob("*.png") if file.stat().st_size > 0}
        evidence.check(name, "both update states rendered in light and dark", pictures == expected,
                       sorted(expected), sorted(pictures))
    elif name == "agents_settings":
        expected = set(settings_captures()) | {"agents-registered"}
        actual = {path.stem for path in directory.glob("*.png") if path.stat().st_size > 0}
        evidence.check(name, "all Settings panes and agent states rendered in light and dark",
                       actual == expected, sorted(expected), sorted(actual))
        for mode in ("light", "dark"):
            for state, labels in (("custom", ("my-agent", "Manual setup")),
                                  ("manual", ("Allow write access", "Create for manual setup")),
                                  ("expanded", ("Allow write access", "Copy config snippet"))):
                key = f"settings-{mode}-{state}"
                rows = harness.read_json(directory / (key + ".png.json"))
                visible = [text for text, y in rows if float(y) > 0.015]
                evidence.check(name, f"{key} shows the agent actions", all(label in visible for label in labels)
                               and (state != "custom" or visible.count("Manual setup") >= 2),
                               labels, visible)
        digests = (directory / "fixture.hash").read_text().splitlines()
        candidates = re.findall(r"(?=([0-9a-f]{32}))", run.stdout + run.stderr)
        private = len(digests) == 2 and all(hashlib.sha256(item.encode()).hexdigest() not in digests for item in candidates)
        evidence.check(name, "issued tokens absent from stdout and stderr", private, True, private)
    else:
        evidence.check(name, "fixture transcript absent from logs", "audio-fixture" not in run.stdout + run.stderr,
                       "absent", "present" if "audio-fixture" in run.stdout + run.stderr else "absent")
    for picture in sorted(directory.glob("*.png")):
        shutil.move(picture, evidence.picture_path(picture.stem))


def settings_captures():
    for mode in ("light", "dark"):
        for pane in ("general", "voice", "agents", "activity", "custom", "manual", "expanded"):
            yield f"settings-{mode}-{pane}"


def agents_settings(evidence):
    headless_ui(evidence, "agents_settings", {
        **{key: f"{key} fits the native four-item preferences toolbar and content" for key in settings_captures()},
        "form": "the Agents pane discovers all fixture clients without activation",
        "openActivity": "the open window follows Activity without activation",
        "top": "changing pane height keeps the top edge in place",
        "bottom": "growing at the bottom of the screen keeps all of General visible",
        "unavailable": "unavailable agent settings preserve the window size and four toolbar items",
        "unknown": "unknown panes fall back to General in both state and toolbar",
        "reopen": "reopening Settings from Activity selects and sizes the existing window",
        "registered": "the registered agent renders in Settings",
        "passive": "opening Agents leaves every client config and credential directory untouched",
        "apps": "sensitive bundle IDs and names stay out of the app picker",
        "timeout": "timed out and previously saved clients need attention",
        "close": "only a complete handshake connects and peer closure clears status",
        "update": "editing access closes the old session without another request",
        "disconnect": "Disconnect closes an idle authenticated session",
        "cleanup": "automatic cleanup confirms revocation without manual instructions",
        "expiry": "expired sessions no longer appear connected",
        "issue": "Connect registers a read-only agent with no apps and a private token file",
        "revoke": "Disconnect rejects the token and restores client settings byte for byte",
    })


def about(evidence):
    checks = {}
    for mode in ("light", "dark"):
        for state, title in (("check", "Check for Updates…"), ("available", "Update Available (v0.2.0)…")):
            key = f"about-{mode}-{state}"
            checks[key + "-safe"] = f"{key} stays beneath the wallpaper without taking focus"
            checks[key + "-width"] = f"{key} keeps a nonresizable 320 pt content width"
            checks[key + "-title"] = f"{key} fits the native About Wield title"
            checks[key + "-button"] = f"{key} fits {title} at intrinsic size with padding"
    headless_ui(evidence, "about", checks, "--verify-about-window")


def grounding_pixels(evidence):
    headless_ui(evidence, "grounding_pixels", {
        "fallback": "blank AX labels fall through to descriptions and placeholders",
        "masked": "the full field and four point margin are opaque gray in the marked PNG",
        "badge": "the numbered mark has black ink at its scaled target",
        "recognized": "Vision reads the visible canvas label and omits the masked label",
        "overlap": "no OCR token overlaps the mask",
    })


def voice_integration(evidence):
    headless_ui(evidence, "voice_integration", {
        "voice_idle": "Guide starts with no capture or panel",
        "voice_listening": "partial text replaces in place and finish closes capture first",
        "voice_routing": "close the dialog cannot quit the application",
        "voice_guiding": "Guide annotates without dispatch or activation",
        "voice_planning": "an empty plan dispatches nothing",
        "voice_awaitingHardwareApproval": "speech, keys, AXPress, early and synthetic events grant nothing",
        "voice_acting": "only one approved menu effect runs even on replay",
        "naturalFinish": "only the current reply finishing hides Pause and retains Guide marks",
        "voice_speaking": "spoken replies stop on interruption and yield to VoiceOver",
        "voice_paused": "pause drops consent and requires a new preview",
        "voice_barge_in": "stop, cancel, input, lock, sleep and Esc halt and reject late results",
        "voice_error": "a refused app cannot start capture",
        "voice_permission_missing": "denial, restriction and revocation close capture",
        "voice_complete": "tile and restore each need a fresh approval",
        "drift": "a changed target cancels dispatch and removes Undo",
        "pauseDone": "Pause is unavailable after completion and preserves Undo",
        "pauseError": "Pause is unavailable on error and preserves recovery instructions",
        "finishTravel": "passive pointer travel can reach Finish Voice while listening",
        "reviewTravel": "Guide stays open on pointer travel to Review",
        "unbroken": "a long unbroken transcript retains its final characters",
        "guideInput": "Guide permits typing and clicks in the app",
        "annotationInput": "a read-only annotation permits input in the app",
        "approvalInput": "only pointer travel can cross the app during approval",
        "doneInput": "ordinary input leaves Done visible",
        "switchApp": "approved open and focus end on the expected foreground change",
        "actingTravel": "pointer movement cancels execution before dispatch",
        "nextStep": "a new observation requires new consent and input cancels pending dispatch",
        "indicators": "loss of mic status stops listening",
    })


def voice_overlay(evidence):
    headless_ui(evidence, "voice_overlay", {
        "onePause": "pausing once interrupts once despite stray speech",
        "resume": "resume resets the menu and clears old instructions without restarting capture",
        "scrollInside": "scrolling in the voice bar preserves preview marks and pending approval",
        "scrollOutside": "scrolling outside the voice bar invalidates approval and marks",
        "meter-light": "the passive light meter has at least 3:1 contrast",
        "meter-dark": "the passive dark meter has at least 3:1 contrast",
        "latest": "changing only the last words changes the visible listening transcript",
        "fullGuide": "Review expands the bar and keeps the entire instruction beyond 240 characters",
        "stationary": "opening Review leaves the armed approval frame unchanged",
        "motion": "Reduce Motion keeps the bar still across two different sound levels",
        "expired": "an expired approval pauses and removes the preview",
        "undo": "only a valid inverse opens an undo preview with no immediate approval",
        "idle": "no HUD or capture on launch",
        "passive": "the bar stays passive with a 400 point width and a 16 point bottom gap",
        "partial": "speech replaces partials and meter updates at most ten times per second",
        "menu": "the status menu and bar agree on the mic state",
        "announce": "no speech or level updates trigger announcements",
        "transparent": "marks pass clicks through and stay out of the accessibility tree",
        "appearance": "light and dark marks draw and avoid capture",
        "unsafe": "unknown capture safety produces no marks",
        "expiry": "marks expire without another event",
        "drift": "display changes clear marks and the session",
        "review": "only explicit review allows keys",
        "mode": "changing modes discards the transcript and approval",
        "approval": "unverified and stale clicks never approve",
        "consume": "each verified preview can be consumed only once",
        "pause": "pause invalidates the approval ID and undo",
        "focus": "no activation or windows above the wallpaper",
    })


def voice_settings(evidence):
    headless_ui(evidence, "voice_settings", {
        "defaults": "Guide and Hold-to-Talk with no shortcut, playback or wake listener",
        "reserved": "Esc, Point and Ask cannot replace a valid shortcut",
        "conflict": "a rejected registration preserves the prior shortcut",
        "persist": "voice preferences survive reload without starting capture",
        "permission": "four permission states and two separate Settings links",
        "privacy": "only available local speech shows the on-device disclosure",
        "form": "Voice settings fit the Settings window and stay passive",
    })


def activity(evidence):
    headless_ui(evidence, "activity", {
        "window": "reopening reuses one window below the wallpaper without activation",
        "off": "choosing retention before opt-in creates no history",
        "settings": "Settings and Activity use one isolated opt-in and retention period",
        "secret": "token-shaped agent identifiers stay out of Activity",
        "inert-light": "literal Markdown and no links or private text in the light accessibility tree",
        "inert-dark": "literal Markdown and no links or private text in the dark accessibility tree",
        "secure": "secure IDs and suppressed labels skip denied history",
        "submit": "submit records Type then paused Return once each with the fixture clock",
        "plain": "sanitized details exclude fixture secrets and direction overrides on disk and clipboard",
        "skipped": "a clock change cannot blank the timeline on skipped append",
        "compact-light": "compact scrolling reaches both actions with Reduce Motion in light mode",
        "compact-dark": "compact scrolling reaches both actions with Reduce Motion in dark mode",
        "filter": "search intersects source and result and counts expiring rows",
        "copy": "inspect-only details copy as plain text to a private pasteboard",
        "delete": "deletion removes one row and prevents stale copies",
        "shorten": "shortening removes the older entries",
        "clear": "clear rejects late writes while preserving opt-in and the audit",
        "blocked": "a failed purge blocks recording across restarts",
        "retry": "retry removes the directory without touching the audit",
    }, "--verify-activity-ui")


def activity_images(evidence, directory, logs):
    states = "off empty timeline filtered no-match detail compact settings delete clear disable error".split()
    expected = {f"activity-{mode}-{state}.png": state for mode in ("light", "dark") for state in states}
    actual = {path.name for path in directory.glob("*.png")}
    evidence.check("activity", "all 24 views rendered", actual == set(expected), sorted(expected), sorted(actual))
    evidence.check("activity", "private fixture values absent from logs",
                   not any(item in logs for item in ("org.example.Editor", "probe-sec-9941", "top-secret-body")),
                   "absent", "checked")
    for name in sorted(actual & set(expected)):
        data = (directory / name).read_bytes()
        state = expected[name]
        size = (520, 400) if state == "compact" else (540, 620) if state in ("settings", "disable") else (720, 560)
        pixels = (int.from_bytes(data[16:20], "big"), int.from_bytes(data[20:24], "big"))
        valid = data.startswith(b"\x89PNG\r\n\x1a\n") and pixels in [size, tuple(x * 2 for x in size)]
        evidence.check("activity", f"{name} dimensions", valid, size, pixels)
