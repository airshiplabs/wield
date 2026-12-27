#!/usr/bin/env python3
"""Compare the app's exact Sparkle requirement, resolved framework and release tools."""

import json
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
