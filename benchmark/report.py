"""Summarize sanitized medians and validate the checked-in results."""
from pathlib import Path
import json
import statistics
import math

names = {"stock": "Stock KOReader", "cyberui": "CyberUI 1.6.2",
         "previous": "Nagi 3.4", "current": "Nagi 3.5"}
for size in (50, 2000):
    data = json.loads(Path(__file__).with_name(f"samples-{size}.json").read_text())
    assert set(data) == set(names)
    print(f"### {size:,} generated EPUBs\n")
    print("| Interface | First screen | Library ready | Live Lua heap |")
    print("| --- | ---: | ---: | ---: |")
    for key, name in names.items():
        rows = data[key]
        assert len(rows) == 9
        for row in rows:
            assert len(row) == 3 and all(math.isfinite(x) and x > 0 for x in row)
            assert row[0] <= row[1]
        ui, library, heap = map(statistics.median, zip(*rows))
        print(f"| {name} | {ui:.2f} ms | {library:.2f} ms | {heap:.3f} MiB |")
    print()
