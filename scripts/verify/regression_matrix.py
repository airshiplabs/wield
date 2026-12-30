#!/usr/bin/env python3
"""Run Wield's verifiers, requiring fresh evidence for each feature."""
import argparse
from datetime import datetime, timezone
import json
import os
import subprocess
import sys
import time

import harness
from desktop_regression import GATE, LIVE, OCCLUSION, PIXELS, SENSITIVE, SETTINGS, VOICE

DESKTOP = "desktop-regression"
AGENTS = "mcp-lifecycle"
IDS = {f"F{i:02}" for i in range(1, 31)}
AX = {("mcp", "mcp", "AX look and writes"), (AGENTS, "F26", "fixture"), (AGENTS, "F28", "fixture")}
AX.update(("app", s, "Accessibility") for s in (
    "launch", "point_and_ask", "paragraph_and_widen", "cancel", "secure_fields", "drag_region",
    "whole_window", "command_connection", "ask_without_pointing", "first_run"))
LIVE_KEYS = {(DESKTOP, s, v[0]) for s, v in LIVE.items()}


def features(live):
    rows = {}

    def add(fid, suite, scenario, *labels):
        rows.setdefault(fid, []).extend((suite, scenario, label) for label in labels)

    add("F01", "app", "about", "both update states rendered in light and dark",
        "about-light-check fits the native About Wield title",
        "about-light-check fits Check for Updates… at intrinsic size with padding")
    for fid, label in [
        ("F01", "About version matches bundle"), ("F02", "General, Voice and Agents render"),
        ("F03", "Accessibility and Screen Recording indicators"),
        ("F04", "connection added, edited, selected and reloaded"),
    ]:
        add(fid, DESKTOP, SETTINGS, fid + " " + label)
    add("F02", DESKTOP, SETTINGS, "F02 Activity renders")
    add("F02", "app", "agents_settings", "all Settings panes and agent states rendered in light and dark")
    add("F02", "app", "first_run", "with no connections Wield opens Settings on launch")
    add("F05", "app", "shipped_build", "the hooked binary contains the hook strings, so the next check can fail",
        "the shipped binary contains no test hooks", "Sparkle.framework signed without Wield's microphone entitlement")
    add("F06", "app", "point_and_ask", "the point-mode shortcut shows the overlay",
        "hovering the label outlines it and names the app and text")
    add("F07", "app", "paragraph_and_widen", "scrolling up widens the outline to the whole text",
        "scrolling down narrows it back")
    add("F08", "app", "point_and_ask", "a click closes the overlay and opens the chat panel",
        "the reply streams in, piece by piece",
        "Esc closes the panel while " + ("WieldFixture keeps focus" if live else "Wield stays in the background"))
    add("F08", "app", "cancel", "Esc cancels point mode without opening a panel")
    add("F09", "app", "drag_region", "dragging a rectangle opens the panel for the selected area")
    add("F10", "app", "secure_fields", "no value or selection was requested from either secure field",
        "the probe is absent from the app log")
    for prefix in ("", "Safari "):
        add("F11", "e2e", "browser", prefix + "selection: one click captures exactly the selected text")
    add("F12", "app", "voice_settings", "Guide and Hold-to-Talk with no shortcut, playback or wake listener",
        "four permission states and two separate Settings links", "only available local speech shows the on-device disclosure")
    add("F13", "voice-audio", "voice", "workspace sleep notification stops capture",
        "system interruption shuts down capture", "the current final transcript completes the release")
    add("F14", "app", "voice_overlay", "marks pass clicks through and stay out of the accessibility tree")
    add("F15", "app", "voice_complete", "tile and restore each need a fresh approval")
    add("F16", "app", "voice_awaitingHardwareApproval", "speech, keys, AXPress, early and synthetic events grant nothing")
    add("F17", DESKTOP, "voice_refusal", *("F17 refuses " + app for app in SENSITIVE))
    add("F18", "make", "verify-voice", "Verified 121 voice approval sequences")
    add("F19", "app", "agents_settings", "opening Agents leaves every client config and credential directory untouched")
    clients = ("claude", "codex", "goose", "cursor", "custom")
    for fid, labels in {
        "F19": ["passive discovery"],
        "F20": ["exclude sensitive IDs and localized aliases"],
        "F21": [c + s for c in clients for s in (" default access", " command and private token file")],
        "F22": [c + " restart, timeout and retry" for c in clients] + [c + " handshake" for c in clients[:3]],
        "F23": ["restart after allowlisting", "restart after write upgrade"],
        "F24": ["restore all four configs byte for byte", "preserve user edit", "credentials absent from logs and store",
                *(c + " live socket closed" for c in clients[:3]), *(c + " registration and credential revoked" for c in clients)],
        "F26": ["secure field redacted", "plain opaque uniform password mask", "marked opaque uniform password mask",
                "badges change the PNG", "canvas OCR excludes password"],
        "F27": [t + " denied" for t in ("click", "type", "click_point", "menu")],
        "F28": ["type, select, click and look after batch", "approved menu", "target drift aborts click"],
    }.items():
        add(fid, AGENTS, fid, *labels)
    add("F24", AGENTS, "F24", "pending approval cannot mutate")
    add("F25", "mcp", "mcp", "offline error in under one second", "owner-only directory and socket",
        "injected foreign peer closed", "overlong request closed")
    add("F28", "mcp", "mcp", "app switch preserves first result and aborts second", "input pauses before step two")
    for fid, group in [("F14", VOICE), ("F15", VOICE), ("F16", VOICE), ("F17", VOICE),
                       ("F29", PIXELS), ("F29", OCCLUSION), ("F30", GATE)]:
        add(fid, DESKTOP, group, LIVE[group][0])
    if live:
        add("F02", DESKTOP, SETTINGS, "F02 live dark toolbar shows Agents", "F02 offscreen dark toolbar shows Agents")
        add("F15", DESKTOP, VOICE, "F15 left half, restore and menu Fixture Marker")
        add("F16", DESKTOP, VOICE, "F16–F17 preview rejects Return, AXPress and posted click then Esc cancels")
        add("F29", DESKTOP, OCCLUSION, "F29 floating window blocks click_point")
        add("F30", DESKTOP, GATE, "F30 no writes dispatched", "credential absent from logs and evidence")
    return rows


def fresh(path, name, commit, start):
    data = json.loads(path.read_text())
    facts = data["facts"]
    stamp = datetime.strptime(facts["When"], "%Y-%m-%d %H:%M:%S UTC").replace(tzinfo=timezone.utc)
    if (data["name"] != name or facts["Commit"] != commit or not int(start) <= stamp.timestamp() <= time.time()
            or not data["checks"] or data["verdict"] not in ("PASS", "INCOMPLETE", "FAIL")):
        raise ValueError(name)
    statuses = {c["result"] for c in data["checks"]}
    expected = "FAIL" if "FAIL" in statuses else "INCOMPLETE" if "BLOCKED" in statuses else "PASS"
    if data["verdict"] != expected:
        raise ValueError(name)
    return data["checks"]


def evaluate(rows, checks, strict):
    blocked = {k for k, v in checks.items() if v == "BLOCKED"}

    def lookup(key):
        if key in checks:
            return checks[key]
        suite, group, label = key
        if suite == AGENTS:
            reason = (suite, "F28" if label == "pending approval cannot mutate" else group, "fixture")
        elif suite == "mcp" and key in rows.get("F28", []):
            reason = (suite, group, "AX look and writes")
        else:
            reason = (suite, group, "Accessibility")
        return "BLOCKED" if reason in AX & blocked else "MISSING"

    results = {}
    for fid in sorted(IDS):
        values = [lookup(k) for k in rows.get(fid, [])]
        results[fid] = next((s for s in ("FAIL", "MISSING", "BLOCKED") if s in values), "PASS" if values else "MISSING")
    if set(rows) != IDS or (set(results.values()) | set(checks.values())) - {"PASS", "BLOCKED"}:
        return results, 1
    if strict and blocked:
        return results, 1
    return results, 2 if blocked - AX - LIVE_KEYS - set(rows["F11"]) else 0


def browser(markdown):
    return {("e2e", "browser", cells[1]): cells[0] for line in markdown.splitlines()[6:]
            if len(cells := line[2:].split(" | ")) >= 4}


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--strict-ci", action="store_true")
    live = not harness.headless()
    strict = parser.parse_args().strict_ci or live or os.getenv("STRICT_CI") == "1" or os.getenv("CI") == "true"
    e = harness.Evidence("regression")
    rows = features(live)
    checks = {}
    failures = []

    def run(*args, env=None, capture=False, verifier=False):
        result = subprocess.run(args, env=env, text=True, stdout=subprocess.PIPE if capture else None)
        if result.returncode and not (result.returncode == 2 and verifier and not strict):
            failures.append(" ".join(args))
        return result

    run("swift", "test", "--disable-keychain", "--force-resolved-versions")
    voice = run("make", "verify-voice", capture=True)
    print(voice.stdout)
    key, = rows["F18"]
    checks[key] = "PASS" if not voice.returncode and key[2] in voice.stdout.splitlines() else "FAIL"
    for test in ("mcp_lifecycle_neg", "desktop_regression_neg", "test_regression_matrix"):
        run(sys.executable, f"scripts/verify/{test}.py")
    for name in ("scripts", "site", "voice-audio", "app", "mcp", AGENTS, DESKTOP):
        if name == "voice-audio" and run("scripts/verify/build.sh").returncode:
            break
        env = os.environ.copy()
        if name in ("mcp", AGENTS):
            env.pop(harness.DESKTOP_PERMIT, None)
        pattern = f"*-{e.commit}-{name}/report.json"
        old = set(harness.EVIDENCE.glob(pattern))
        start = time.time()
        result = run(sys.executable, "scripts/verify/" + name.replace("-", "_") + ".py", env=env, verifier=True)
        try:
            path, = set(harness.EVIDENCE.glob(pattern)) - old
            records = fresh(path, name, e.commit, start)
            for record in records:
                key = name, record["scenario"], record["check"]
                if checks.get(key, "PASS") == "PASS":
                    checks[key] = record["result"]
            if result.returncode == 2 and not any(r["result"] == "BLOCKED" for r in records):
                failures.append(name)
        except (ValueError, KeyError, TypeError, OSError):
            failures.append(name)

    if live:
        report = harness.ROOT / "build/e2e/report.md"
        start = time.time_ns()
        run("make", "e2e", env=dict(os.environ, WIELD_APP="build/Wield.app", WIELD_E2E_OUT="build/e2e"))
        if report.exists() and report.stat().st_mtime_ns >= start:
            checks.update(browser(report.read_text()))
    else:
        for key in rows["F11"]:
            checks[key] = "BLOCKED"
    results, code = evaluate(rows, checks, strict)
    if ("scripts", "release", "the pushed tag carries a valid signature") not in checks:
        failures.append("scripts")
    if ("site", "desktop-light", "no console errors, warnings, or uncaught exceptions") not in checks:
        failures.append("site")
    if failures or harness.git("rev-parse", "--short", "HEAD") != e.commit:
        code = 1
    counts = {s: list(results.values()).count(s) for s in ("PASS", "FAIL", "MISSING", "BLOCKED")}
    lines = [f"## Regression {e.commit}", "", " · ".join(f"{n} {s}" for s, n in counts.items()),
             "", "| Feature | Result | Evidence |", "|---|---|---|"]
    for fid, status in results.items():
        lines.append(f"| {fid} | {status} | " + ", ".join(dict.fromkeys(k[1] for k in rows.get(fid, []))) + " |")
    if failures:
        lines.append("\nFailed: " + ", ".join(failures))
    summary = "\n".join(lines) + "\n"
    print(summary)
    (e.directory / "report.md").write_text(summary)
    (e.directory / "report.json").write_text(json.dumps(dict(facts=dict(e.facts), features=results,
        evidence=rows, failures=failures, counts=counts, exit=code), indent=2))
    if os.getenv("GITHUB_STEP_SUMMARY"):
        with open(os.environ["GITHUB_STEP_SUMMARY"], "a") as output:
            output.write(summary)
    return code


if __name__ == "__main__":
    sys.exit(main())
