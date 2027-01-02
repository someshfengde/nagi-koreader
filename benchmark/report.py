"""Reproduce the released tables with the same validation as the hosted run."""
import json
import re
from ci import ROOT, CORPORA, table

version = re.search(r'version\s*=\s*"([\d.]+)"', (ROOT / "nagi.koplugin/_meta.lua").read_text())[1]
labels = {"stock": "Stock KOReader", "cyberui": "CyberUI 1.7.1", "current": f"Nagi {version}"}
for size in CORPORA:
    samples = json.loads((ROOT / f"benchmark/samples-{size}.json").read_text())
    print(f"### {size:,} generated EPUBs\n")
    print(table(samples, labels), end="\n\n")
