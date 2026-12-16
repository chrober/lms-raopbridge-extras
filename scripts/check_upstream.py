#!/usr/bin/env python3
"""Static compatibility smoke checks against actual checked-out upstream sources.
These checks do not prove playback semantics or constitute a live LMS test.
"""
import argparse
import re
import xml.etree.ElementTree as ET
from pathlib import Path

parser = argparse.ArgumentParser()
parser.add_argument("lms", type=Path)
parser.add_argument("raop", type=Path)
args = parser.parse_args()
contracts = {
    "Slim/Utils/PluginManager.pm": [r"sub\s+isEnabled\b", r"preinitPlugin\s+initPlugin\s+postinitPlugin"],
    "Slim/Control/Request.pm": [r"sub\s+subscribe\b", r"sub\s+unsubscribe\b", r"sub\s+getRequestString\b", r"sub\s+client\b"],
    "Slim/Player/Source.pm": [r"sub\s+playmode\b", r"sub\s+songTime\b", r"sub\s+gototime\b"],
    "Slim/Utils/Timers.pm": [r"(?:sub\s+setTimer\b|\*setTimer\s*=)", r"sub\s+killTimers\b"],
    "Slim/Utils/Prefs/Namespace.pm": [r"sub\s+client\b"],
    "Slim/Utils/Log.pm": [r"sub\s+addLogCategory\b"],
    "Slim/Web/Settings.pm": [r"sub\s+needsClient\b", r"sub\s+validFor\b", r"sub\s+prefs\b"],
}
errors = []
for file, patterns in contracts.items():
    text = (args.lms / file).read_text(errors="replace")
    for pattern in patterns:
        if not re.search(pattern, text):
            errors.append(f"{file}: missing {pattern}")
root = ET.parse(args.raop / "plugin/install.xml").getroot()
if root.findtext("module") != "Plugins::RaopBridge::Plugin":
    errors.append("RaopBridge module identity changed")
c = (args.raop / "application/squeeze2raop/squeeze2raop.c").read_text(errors="replace")
if not re.search(r'#define\s+MODEL_NAME_STRING\s+"RaopBridge"', c):
    errors.append("RaopBridge default model name changed")
for error in errors:
    print(error)
if errors:
    raise SystemExit(1)
print("Static LMS API and RaopBridge identity contracts passed.")
