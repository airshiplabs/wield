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
        capture_output=True, text=True, timeout=20,
    )
    if not evidence.check(name, "the headless UI probe finished", run.returncode == 0, 0, run.returncode):
        return
    data = json.loads(run.stdout)
    for key, label in checks.items():
        scenario = key if name == "voice_integration" and key.startswith("voice_") else name
        evidence.check(scenario, label, data.get(key) is True, True, data.get(key))
    if name == "about":
        expected = {f"about-{mode}-{state}.png" for mode in ("light", "dark") for state in ("check", "available")}
        pictures = {file.name for file in directory.glob("*.png") if file.stat().st_size > 0}
        evidence.check(name, "both update states rendered in light and dark", pictures == expected,
                       sorted(expected), sorted(pictures))
    elif name == "agents_settings":
        digests = (directory / "fixture.hash").read_text().splitlines()
        candidates = re.findall(r"(?=([0-9a-f]{32}))", run.stdout + run.stderr)
        private = len(digests) == 2 and all(hashlib.sha256(item.encode()).hexdigest() not in digests for item in candidates)
        evidence.check(name, "issued tokens absent from stdout and stderr", private, True, private)
    else:
        evidence.check(name, "fixture transcript absent from logs", "audio-fixture" not in run.stdout + run.stderr,
                       "absent", "present" if "audio-fixture" in run.stdout + run.stderr else "absent")
    for picture in sorted(directory.glob("*.png")):
        shutil.move(picture, evidence.picture_path(picture.stem))


def agents_settings(evidence):
    headless_ui(evidence, "agents_settings", {
        "form": "the Agents tab renders at 540 by 620 without activation",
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
