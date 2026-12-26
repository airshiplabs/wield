#!/usr/bin/env python3
"""Generate or verify the single-release Sparkle feed against the app's public key."""

import argparse
import base64
import datetime
import email.utils
from pathlib import Path
import plistlib
import subprocess
import tempfile
import xml.etree.ElementTree as ET

ROOT = Path(__file__).resolve().parents[1]
RELEASES = "https://github.com/airshiplabs/wield/releases"
SPARKLE = "{http://www.andymatuschak.org/xml-namespaces/sparkle}"
ET.register_namespace("sparkle", SPARKLE[1:-1])


def require(ok, message):
    if not ok:
        raise ValueError(message)


def decode(value, size):
    data = base64.b64decode(value, validate=True)
    require(len(data) == size, "invalid Ed25519 key or signature length")
    return data


def configuration(plist, version):
    info = plistlib.loads(plist.read_bytes())
    require(info["CFBundleShortVersionString"] == info["CFBundleVersion"] == version, "version mismatch")
    require(info["SUFeedURL"] == RELEASES + "/latest/download/appcast.xml", "expected the HTTPS release feed")
    require(info["SUEnableAutomaticChecks"] is False and info["SUAllowsAutomaticUpdates"] is False
            and "WieldDevelopmentFeed" not in info, "invalid release settings")
    return decode(info["SUPublicEDKey"], 32)


def verify_signature(dmg, signature, public):
    with tempfile.TemporaryDirectory() as temp:
        key = Path(temp) / "public.der"
        sig = Path(temp) / "signature"
        # RFC 8410 SubjectPublicKeyInfo for an Ed25519 public key.
        key.write_bytes(bytes.fromhex("302a300506032b6570032100") + public)
        sig.write_bytes(decode(signature, 64))
        subprocess.run(["openssl", "pkeyutl", "-verify", "-pubin", "-inkey", key, "-keyform", "DER",
                        "-rawin", "-in", dmg, "-sigfile", sig], check=True)


def generate(version, url, dmg, private, notes):
    signer = ROOT / ".build/sparkle/sparkle-bin/sign_update"
    signature = subprocess.check_output([signer, "--ed-key-file", private, "-p", dmg], text=True).strip()
    rss = ET.Element("rss", version="2.0")
    channel = ET.SubElement(rss, "channel")
    ET.SubElement(channel, "title").text = "Wield"
    item = ET.SubElement(channel, "item")
    ET.SubElement(item, "title").text = "Wield " + version
    ET.SubElement(item, SPARKLE + "version").text = version
    ET.SubElement(item, SPARKLE + "shortVersionString").text = version
    ET.SubElement(item, SPARKLE + "minimumSystemVersion").text = "14.0"
    ET.SubElement(item, "pubDate").text = email.utils.format_datetime(datetime.datetime.now(datetime.timezone.utc))
    ET.SubElement(item, "description", {SPARKLE + "format": "markdown"}).text = notes
    ET.SubElement(item, "enclosure", {
        "url": url, "length": str(dmg.stat().st_size), "type": "application/octet-stream",
        SPARKLE + "edSignature": signature,
    })
    ET.indent(rss)
    return ET.tostring(rss, encoding="utf-8", xml_declaration=True)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("version")
    parser.add_argument("--plist", type=Path, default=ROOT / "Resources/Info.plist")
    parser.add_argument("--directory", type=Path, default=ROOT / "build")
    action = parser.add_mutually_exclusive_group(required=True)
    action.add_argument("--check-config", action="store_true")
    action.add_argument("--verify", action="store_true")
    action.add_argument("--ed-key-file", type=Path)
    args = parser.parse_args()
    version = args.version
    subprocess.run([ROOT / "scripts/check-version.sh", version], check=True)
    public = configuration(args.plist, version)
    if args.check_config:
        return

    dmg = args.directory / f"Wield-{version}.dmg"
    url = f"{RELEASES}/download/v{version}/{dmg.name}"
    feed = args.directory / "appcast.xml"
    with (ROOT / "CHANGELOG.md").open() as changelog:
        notes = subprocess.check_output([ROOT / "scripts/release-notes.sh", version],
                                        stdin=changelog, text=True).strip()
    xml = feed.read_bytes() if args.verify else generate(version, url, dmg, args.ed_key_file, notes)
    items = ET.fromstring(xml).findall("channel/item")
    require(len(items) == 1, "expected one release")
    item = items[0]
    for field, expected in [("version", version), ("shortVersionString", version), ("minimumSystemVersion", "14.0")]:
        require(item.findtext(SPARKLE + field) == expected, "invalid " + field)
    description = item.find("description")
    require(description is not None and description.get(SPARKLE + "format") == "markdown"
            and description.text == notes, "release notes mismatch")
    enclosures = item.findall("enclosure")
    require(len(enclosures) == 1, "expected one enclosure")
    enclosure = enclosures[0]
    require(enclosure.get("url") == url, "expected the HTTPS release DMG")
    require(enclosure.get("length") == str(dmg.stat().st_size), "invalid DMG length")
    verify_signature(dmg, enclosure.get(SPARKLE + "edSignature", ""), public)
    if not args.verify:
        feed.write_bytes(xml)


if __name__ == "__main__":
    try:
        main()
    except (KeyError, ValueError, OSError, ET.ParseError, subprocess.CalledProcessError) as error:
        raise SystemExit(f"appcast: {error}")
