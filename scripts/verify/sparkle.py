#!/usr/bin/env python3
"""Verify Sparkle pins and the shipped updater."""

import base64
import json
import plistlib
import re

import harness


def check_versions(evidence):
    root = harness.ROOT
    manifest = json.loads(harness.run("swift", "package", "--package-path", root,
                                      "--disable-keychain", "dump-package").stdout)
    resolved = json.loads((root / "Package.resolved").read_text())
    script = (root / "scripts/sparkle.sh").read_text()

    # Require one exact version in each file. Missing or duplicate pins must fail.
    versions = {
        "Package.swift": [
            version for dependency in manifest["dependencies"]
            for source in dependency.get("sourceControl", []) if source["identity"] == "sparkle"
            for version in source["requirement"].get("exact", [])
        ],
        "Package.resolved": [
            pin["state"]["version"] for pin in resolved["pins"] if pin["identity"] == "sparkle"
        ],
        "scripts/sparkle.sh": re.findall(r"^[ \t]*version=(.*)$", script, re.MULTILINE),
    }
    tools = versions["scripts/sparkle.sh"]
    return evidence.check(
        "package", "Sparkle versions match", len(tools) == 1 and all(pins == tools for pins in versions.values()),
        "one matching exact version in all three files", versions,
    )


def check_bundle(evidence, name, app, info):
    evidence.check(name, "Sparkle rejects package updates", info.get("SUAllowsPackageUpdates") is False,
                   False, info.get("SUAllowsPackageUpdates"))
    feed = "https://github.com/airshiplabs/wield/releases/latest/download/appcast.xml"
    evidence.check(name, "the app checks the HTTPS feed quietly", info["SUFeedURL"] == feed
                   and info["SUEnableAutomaticChecks"] is False and info["SUAllowsAutomaticUpdates"] is False,
                   feed, info["SUFeedURL"])
    source = plistlib.loads((harness.ROOT / "Resources/Info.plist").read_bytes())
    key = info["SUPublicEDKey"]
    size = len(base64.b64decode(key, validate=True))
    evidence.check(name, "the bundle contains Wield's 32-byte Sparkle public key",
                   key == source["SUPublicEDKey"] and size == 32, "32 bytes matching Resources/Info.plist",
                   f"{size} bytes, matches source: {key == source['SUPublicEDKey']}")
    framework = app / "Contents/Frameworks/Sparkle.framework"
    for helper in ["", "XPCServices/Installer.xpc", "XPCServices/Downloader.xpc", "Autoupdate", "Updater.app"]:
        path = framework / "Versions/Current" / helper if helper else framework
        harness.run("codesign", "--verify", "--strict", path)
        rights = harness.run("codesign", "-d", "--entitlements", "-", "--xml", path).stdout
        evidence.check(name, (helper or "Sparkle.framework") + " signed without Wield's microphone entitlement",
                       "com.apple.security.device.audio-input" not in rights, "no microphone", rights or "none")
