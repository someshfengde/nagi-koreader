"""Check repository-relative Markdown links, anchors and image assets offline."""
import re
from pathlib import Path
from urllib.parse import unquote, urlsplit
from xml.etree import ElementTree

ROOT = Path(__file__).resolve().parents[1]
files = [ROOT / f for f in ("README.md", "CONTRIBUTING.md", "CHANGELOG.md",
                            "docs/guide.md", "benchmark/README.md")]
count = 0
for source in files:
    for link in re.findall(r'\]\(([^)]+)\)|(?:src|href)="([^"]+)"', source.read_text(encoding="utf8")):
        url = urlsplit(link[0] or link[1])
        if url.scheme or url.netloc:
            continue
        target = (source.parent / unquote(url.path)).resolve() if url.path else source
        if not target.is_relative_to(ROOT) or not target.is_file():
            raise SystemExit(f"Missing or invalid link in {source.name}: {link}")
        if target.suffix == ".svg":
            ElementTree.parse(target)
        if target.suffix == ".png" and not target.read_bytes().startswith(b"\x89PNG\r\n\x1a\n"):
            raise SystemExit(f"Invalid PNG: {target}")
        if url.fragment:
            headings = re.findall(r"^#+ (.+)$", target.read_text(encoding="utf8"), re.M)
            anchors = {re.sub(r"[^\w -]", "", h.lower()).replace(" ", "-") for h in headings}
            if unquote(url.fragment) not in anchors:
                raise SystemExit(f"Missing heading in {target.name}: {url.fragment}")
        count += 1
print(f"Verified {count} local documentation links and assets.")
