#!/usr/bin/env python3
"""Usage: app.py [scenario ...]

Drives the hooked Wield through the end-to-end scenarios and writes the
evidence to build/verify/evidence/<time>-<commit>-app/. With no arguments it runs every
scenario. An unknown name prints the list of scenarios.

Build first with scripts/verify/build.sh. Runs headless: the windows stay
beneath the wallpaper and input goes straight to Wield, so the pointer, the
keyboard, and the screen are left alone. With WIELD_TAKE_DESKTOP=1 it uses
real pointer and keyboard events and takes all three for about a minute, as
.github/workflows/desktop-checks.yml does on a GitHub Mac.

Exit status: 0 when every check passed, 1 when any failed, 2 when none failed
but some could not run."""

import datetime
import os
import plistlib
import re
import statistics
import sys
import traceback
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import harness
from hook_markers import MARKERS, EXCLUDED
import sparkle
from app_session import FIXTURE, Interference, Run, Watch, app_in_the_way, cdhash, watch
from chat_scenarios import activity_capture, ask_without_pointing, cancel, command_connection, first_run, launch
from point_scenarios import drag_region, paragraph_and_widen, point_and_ask, secure_fields, whole_window
from ui_probe import about, activity, agents_settings, grounding_pixels, voice_integration, voice_overlay, voice_settings

README_TARGETS_MS = {"hotkey-to-overlay": 50, "click-to-input": 100}
NOT_COVERED = [
    "Speech input (needs a microphone and a voice).",
    "Physical interaction with Settings controls.",
    "Clicking the menu-bar icon and its menu.",
    "Clicking the connection menu in the chat panel; scenarios switch connections through the test hook.",
    "A second display, full-screen apps, and apps other than the fixture.",
    "Real model providers and agent commands; the stubs stand in for them.",
    "The Developer ID signature and notarization of a release.",
]


HEADLESS_NOT_COVERED = [
    "Real pointer and key events, and macOS delivering the global shortcuts. The Desktop checks workflow covers them.",
    "That the app underneath keeps focus when the panel opens. The Desktop checks workflow covers it.",
    "Screenshots of the pointed-at content. A headless run never records the screen. The Desktop checks workflow covers them.",
]


def shipped_build(evidence):
    name = "shipped_build"
    app = harness.ROOT / "build" / "Wield.app"
    binary = app / "Contents" / "MacOS" / "Wield"
    built = harness.run(harness.ROOT / "scripts" / "bundle.sh", check=False)
    if not evidence.check(
        name, "scripts/bundle.sh builds the app without the test hooks", built.returncode == 0,
        "exit 0", "exit %d: %s" % (built.returncode, built.stderr.strip()[-400:]),
    ):
        return
    signed = harness.run("codesign", "--verify", "--strict", app, check=False)
    evidence.check(name, "the shipped app's signature verifies", signed.returncode == 0, "exit 0", signed.stderr.strip() or "exit 0")

    info = plistlib.loads((app / "Contents/Info.plist").read_bytes())
    version = info["CFBundleShortVersionString"]
    evidence.check(name, "bundle versions match", version == info["CFBundleVersion"],
                   version, info["CFBundleVersion"])
    sparkle.check_bundle(evidence, name, app, info)
    for bundle, expected in [(app, "com.airshiplabs.wield"), (harness.WIELD_APP, "com.airshiplabs.wield.verify")]:
        identifier = plistlib.loads((bundle / "Contents/Info.plist").read_bytes())["CFBundleIdentifier"]
        signature = harness.run("codesign", "-dv", bundle).stderr
        signed_ids = re.findall(r"^Identifier=(.+)$", signature, re.MULTILINE)
        evidence.check(name, f"{expected} in Info.plist and signature",
                       identifier == expected and signed_ids == [expected],
                       [expected, expected], [identifier, *signed_ids])

    def hook_strings(path, names):
        strings = harness.run("strings", "-a", path).stdout
        return [marker for marker in names if marker in strings]

    evidence.check(
        name, "the hooked binary contains the hook strings, so the next check can fail",
        hook_strings(harness.WIELD_BINARY, MARKERS) == MARKERS, MARKERS, hook_strings(harness.WIELD_BINARY, MARKERS),
    )
    evidence.check(
        name, "the shipped binary contains no test hooks", hook_strings(binary, EXCLUDED) == [], [], hook_strings(binary, EXCLUDED),
    )


SCENARIOS = [
    ("about", None, about),
    ("grounding_pixels", None, grounding_pixels),
    ("voice_integration", None, voice_integration),
    ("voice_overlay", None, voice_overlay),
    ("voice_settings", None, voice_settings),
    ("agents_settings", None, agents_settings),
    ("activity", None, activity),
    ("launch", "stub", launch),
    ("point_and_ask", "stub", point_and_ask),
    ("whole_window", "stub", whole_window),
    ("secure_fields", "stub", secure_fields),
    ("paragraph_and_widen", "stub", paragraph_and_widen),
    ("drag_region", "stub", drag_region),
    ("command_connection", "stub", command_connection),
    ("ask_without_pointing", "stub", ask_without_pointing),
    ("cancel", "stub", cancel),
    ("activity_capture", "stub", activity_capture),
    ("first_run", "empty", first_run),
    ("shipped_build", None, shipped_build),
]


def attempt(evidence, name, body, settle):
    try:
        settle()
        body()
    except Interference as interference:
        evidence.check(name, "nothing else moved the pointer during the scenario", False, "the pointer stays where the run put it", interference)
    except harness.Failure as failure:
        evidence.check(name, "the scenario ran to its end", False, "no error", failure)
    except Exception:
        evidence.check(name, "the scenario ran to its end", False, "no error", traceback.format_exc())


def timings(evidence, log):
    rows = []
    for step, target in README_TARGETS_MS.items():
        values = [float(value) for value in re.findall(r"%s ([\d.]+) ms" % step, log)]
        if values:
            rows.append([step, len(values), "%.1f" % statistics.median(values), "%.1f" % max(values), "under %d" % target])
    if rows:
        evidence.tables.append((
            "Timings (reported, not checked: machine load changes them)",
            ["Step", "Samples", "Median ms", "Slowest ms", "README target ms"], rows,
        ))


def with_session(evidence, profile, scenarios):
    try:
        session, desktop = harness.up(empty_profile=profile == "empty")
    except harness.DesktopUnavailable as unavailable:
        evidence.blocked("setup", "the %s session started" % profile, str(unavailable))
        return
    except harness.Failure as failure:
        evidence.check("setup", "the %s session started" % profile, False, "stub model, fixture, and Wield running", failure)
        return
    took = utc_time()
    with desktop:
        drive(evidence, profile, scenarios, session)
    evidence.facts.append((
        "Desktop, %s session" % profile,
        "waited %s s, held %s to %s UTC" % (session["waitedForDesktop"], took, utc_time()),
    ))


def utc_time():
    return datetime.datetime.now(datetime.timezone.utc).strftime("%H:%M:%S")


def drive(evidence, profile, scenarios, session):
    try:
        run = Run(evidence, session)
        state = run.wield.state()
        if run.headless and not state["accessibility"]:
            for name, _, _ in scenarios:
                evidence.blocked(name, "Accessibility", "Accessibility is off for WieldVerify")
            return
        if not evidence.check(
            "setup", "Accessibility is on for the hooked Wield", state["accessibility"], "on",
            "off. Turn on Wield in System Settings > Privacy & Security > Accessibility, then run again.",
        ):
            return
        intruder = None if run.headless else app_in_the_way(run)
        if intruder:
            evidence.blocked(
                "setup", "the fixture or Wield is in front before any key is typed",
                "%s is in front. Nothing was typed. macOS shows an alert the first time Wield records the "
                "screen from a path, and again every 30 days; it closes when Wield quits, which this run has "
                "now done. If that was the alert, run again. Any other dialog is the user's to answer."
                % intruder,
            )
            return
        with Watch(run) as watch:
            for name, _, body in scenarios:
                attempt(evidence, name, lambda: body(run), run.settle)
        if run.headless:
            evidence.check(
                "teardown", "no window came into view and neither app became active during the %s scenarios" % profile,
                watch.samples > 0 and not watch.seen, "nothing in view, neither app active",
                sorted(watch.seen) or "nothing in %d samples" % watch.samples,
            )
        pid = session["pids"]["WieldVerify"]
        evidence.check(
            "teardown", "Wield is still running after the %s scenarios" % profile,
            "WieldVerify" in harness.process_name(pid), "process %d alive" % pid, harness.process_name(pid) or "gone",
        )
        attempt(evidence, "teardown", lambda: timings(evidence, run.collect()), run.settle)
    finally:
        harness.down()
    left = [
        thing for thing, present in (
            ("the stub key in the Keychain", harness.keychain_has_stub_key(harness.KEYCHAIN_SERVICE)),
            ("the session file", harness.SESSION_FILE.exists()),
            ("the shared copy of the app", harness.SHARED_APP.exists()),
            ("the verify defaults", harness.run("defaults", "read", harness.DEFAULTS_DOMAIN, check=False).returncode == 0),
        ) if present
    ] + [
        "process %d (%s)" % (pid, name) for name, pid in session["pids"].items() if name in harness.process_name(pid)
    ]
    evidence.check(
        "teardown", "stopping the %s session leaves nothing behind" % profile,
        not left, "no Keychain item, session file, app copy, defaults, or process", left or "nothing left",
    )


def main(names):
    known = [name for name, _, _ in SCENARIOS]
    unknown = [name for name in names if name not in known]
    if unknown:
        sys.exit("error: unknown scenario %s\nscenarios: %s" % (", ".join(unknown), ", ".join(known)))
    selected = [scenario for scenario in SCENARIOS if not names or scenario[0] in names]

    headless = harness.headless()
    evidence = harness.Evidence("app", NOT_COVERED + (HEADLESS_NOT_COVERED if headless else []))
    evidence.facts.append(("Input", "headless, sent straight to Wield" if headless else "real pointer and key events"))
    if harness.WIELD_APP.exists():
        evidence.facts.append(("Hooked app CDHash", cdhash(harness.WIELD_APP)))
    for profile in ("stub", "empty"):
        group = [scenario for scenario in selected if scenario[1] == profile]
        if group:
            with_session(evidence, profile, group)
    for name, _, body in [scenario for scenario in selected if scenario[1] is None]:
        attempt(evidence, name, lambda: body(evidence), lambda: None)
    # Live input covers the keyboard. Simulated speech needs a separate headless profile.
    capture = [scenario for scenario in selected if scenario[0] == "activity_capture"]
    if not headless and capture:
        os.environ.pop(harness.DESKTOP_PERMIT, None)
        report = harness.Evidence("activity-capture", HEADLESS_NOT_COVERED)
        with_session(report, "stub", capture)
        evidence.check("activity_capture", "headless recording checks pass", report.write() == 0,
                       "exit 0", report.directory.name)
    sys.exit(evidence.write())


if __name__ == "__main__":
    main(sys.argv[1:])
