#!/usr/bin/env python3
"""Verify exact task75 file bytes from a future authorized checkout; no network/build."""
import hashlib
import json
import re
from pathlib import Path

root = Path(__file__).resolve().parents[2]
manifest = json.loads((root / "release-preflight/task75/source-manifest.json").read_text())
def require(ok, reason):
    if not ok:
        raise SystemExit("BLOCKED: " + reason)

require(manifest["lockedSource"] == "87d0ae259633494f3e4370acdebc8de633e9f6f5", "wrong source revision")
require(manifest["candidateBuild"] is None and manifest["diagnosticLiveApproved"] is False, "unexpected activation")
files = manifest["files"]
logs = manifest["retained"]["prior397"]
require(len(files) == len({x["path"] for x in files}) == 109, "source pin count")
require(len(logs) == 18, "historical log count")
for f in files + logs:
    p = root / f["path"]
    require(p.is_file(), "missing " + f["path"])
    b = p.read_bytes()
    sha = hashlib.sha1(b"blob " + str(len(b)).encode() + b"\0" + b).hexdigest()
    require(sha == f["gitBlob"], "source mismatch " + f["path"])
project = (root / "clean-discovery-project.yml").read_text()
swift = re.findall(r"^      - ([^ ]+\.swift)$", project, re.M)
require(len(swift) == len(set(swift)) == 21, "target Swift count")
require(set(swift) <= {f["path"] for f in files}, "unpinned target")
ui = (root / "clean-discovery-app/CleanDiscoveryApp.swift").read_text()
require(ui.count("private static let diagnosticLiveApproved = false") == 1, "live UDP diagnostic gate")
print("PASS 109 source/evidence byte pins, 18 historical log pins, 21 Swift target paths")
