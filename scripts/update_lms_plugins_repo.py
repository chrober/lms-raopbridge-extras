#!/usr/bin/env python3
"""Update only the platform-independent Airplay Bridge Extras feed entry."""
import argparse
import re
import xml.etree.ElementTree as ET
from pathlib import Path

NAME = "RaopBridgeExtras"
BASE = "https://github.com/chrober/lms-raopbridge-extras/releases/download"

def update(path, version, url, sha, minimum="8.5"):
    if not re.fullmatch(r"[0-9]+\.[0-9]+\.[0-9]+", version):
        raise ValueError("Stable semantic version required")
    if not re.fullmatch(r"[0-9]+(?:\.[0-9]+)+", minimum):
        raise ValueError("Invalid minimum LMS version")
    if url != f"{BASE}/v{version}/lms-raopbridge-extras-{version}.zip":
        raise ValueError("Expected immutable versioned release URL")
    if not re.fullmatch(r"[0-9a-f]{40}", sha):
        raise ValueError("Expected lowercase SHA-1")
    tree = ET.parse(path)
    root = tree.getroot()
    if root.tag != "extensions":
        raise ValueError("Unexpected feed root")
    plugins = root.find("plugins")
    if plugins is None:
        raise ValueError("Missing plugins section")
    existing = [p for p in plugins.findall("plugin") if p.get("name") == NAME]
    for p in existing:
        old = p.get("version", "")
        if not re.fullmatch(r"[0-9]+\.[0-9]+\.[0-9]+", old):
            raise ValueError("Unexpected existing plugin version")
        if tuple(map(int, old.split("."))) > tuple(map(int, version.split("."))):
            raise ValueError("Refusing to downgrade existing feed entry")
        if old == version and (p.findtext("sha") != sha or p.findtext("url") != url):
            raise ValueError("Refusing to replace existing version with different asset")
    for p in existing:
        plugins.remove(p)
    p = ET.SubElement(plugins, "plugin", name=NAME, version=version, minTarget=minimum, maxTarget="*")
    ET.SubElement(p, "title", lang="EN").text = "Airplay Bridge Extras"
    ET.SubElement(p, "desc", lang="EN").text = "Optional enhancements for the AirPlay bridge."
    ET.SubElement(p, "url").text = url
    ET.SubElement(p, "sha").text = sha
    ET.SubElement(p, "creator").text = "Christoph O'Bermair"
    ET.SubElement(p, "category").text = "hardware"
    ET.indent(tree, space="  ")
    tree.write(path, encoding="utf-8", xml_declaration=True)

if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--repo-xml", type=Path, required=True)
    parser.add_argument("--version", required=True)
    parser.add_argument("--url", required=True)
    parser.add_argument("--sha", required=True)
    parser.add_argument("--min-target", default="8.5")
    args = parser.parse_args()
    update(args.repo_xml, args.version, args.url, args.sha, args.min_target)
