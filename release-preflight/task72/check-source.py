#!/usr/bin/env python3
"""Read-only verification of the task72 immutable source packet; no build or network."""
import hashlib
import json
import re
import subprocess
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
M = json.loads((ROOT / "release-preflight/task72/source-manifest.json").read_text())
def require(ok, reason):
    if not ok:
        raise SystemExit("BLOCKED: " + reason)
require(M["lockedSource"] == "9ca17653c382a9c131d1643ceb2b34c0fb227d0d", "unexpected source pin")
require(M["candidateBuild"] is None and M["diagnosticLiveApproved"] is False, "unexpected release authorization")
require(len(M["files"]) == 87 and len({x["path"] for x in M["files"]}) == 87, "source lock cardinality")
# The manifest is committed after the source snapshot. Compare exact pinned
# blobs in the checkout rather than requiring checkout HEAD == source snapshot.
for f in M["files"] + M["retained"]["prior397"]:
    p = ROOT / f["path"]
    require(p.is_file(), "missing " + f["path"])
    b = p.read_bytes()
    sha = hashlib.sha1(b"blob " + str(len(b)).encode() + b"\0" + b).hexdigest()
    require(sha == f["gitBlob"], "source mismatch " + f["path"])
project = (ROOT / "clean-discovery-project.yml").read_text()
swift = re.findall(r"^      - ([^ ]+\.swift)$", project, re.M)
require(len(swift) == len(set(swift)) == 21, "target Swift count")
require(all(x in {f["path"] for f in M["files"]} for x in swift), "unpinned Swift source")
ui = (ROOT / "clean-discovery-app/CleanDiscoveryApp.swift").read_text()
require(ui.count("private static let diagnosticLiveApproved = false") == 1, "diagnostic gate")
print("PASS 87 locked file blobs and 18 historical log pins; 21 target Swift files; source-only")
