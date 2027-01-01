"""Run the release benchmark on an isolated Apple Silicon runner."""
import hashlib
import json
import math
import os
from pathlib import Path
import platform
import re
import statistics
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[1]
OTA = "https://github.com/koreader/koreader/releases/download/ota/"
BUILD = "koreader-macos-11.0-arm64-v2026.07.2-474-gf2b9777_2026-12-31.7z"
DIGEST = "f1083425d9fb516d1e691d0d8f1872336a1956abe63c830e39a931ede8b27e9a"
CORPORA = (50, 2000)
RUNS = 15


def download(url, target):
    return subprocess.check_output([
        "curl", "--silent", "--show-error", "--location", "--proto", "=https",
        "--retry", "3", "--max-time", "120", "--output", target,
        "--write-out", "%{http_code}", url,
    ], text=True)


def install_reader(tmp):
    archive = tmp / "reader.7z"
    name, digest = BUILD, DIGEST
    status = download(OTA + name, archive)
    if status == "404":
        # Nightlies rotate. Fetch every stack against ONE verified replacement.
        index = tmp / "ota.json"
        if download("https://api.github.com/repos/koreader/koreader/releases/tags/ota", index) != "200":
            raise RuntimeError("KOReader build expired and OTA metadata is unavailable")
        assets = [a for a in json.loads(index.read_text())["assets"]
                  if re.fullmatch(r"koreader-macos-[\d.]+-arm64-[\w.\-]+\.7z", a["name"])
                  and re.fullmatch(r"sha256:[a-f0-9]{64}", a.get("digest") or "")]
        if not assets:
            raise RuntimeError("No GitHub SHA256 digest for a macOS ARM64 build")
        asset = max(assets, key=lambda a: a["created_at"])
        name, digest = asset["name"], asset["digest"].split(":")[1]
        print(f"::warning::Pinned nightly expired. Using {name} for all stacks.")
        status = download(OTA + name, archive)
    if status != "200" or hashlib.sha256(archive.read_bytes()).hexdigest() != digest:
        raise RuntimeError(f"Could not verify {name} (HTTP {status})")
    subprocess.run(["/usr/bin/tar", "-xf", archive, "-C", tmp], check=True)
    reader = tmp / "KOReader.app/Contents/koreader"
    if not (reader / "reader.lua").is_file():
        raise RuntimeError("Unexpected KOReader archive structure")
    (reader / "luajit").chmod(0o755)
    return reader, {"archive": name, "sha256": digest, "revision": (reader / "git-rev").read_text().strip()}


def table(samples, labels):
    if set(samples) != set(labels):
        raise ValueError("Unexpected benchmark configurations")
    lines = ["| Interface | First screen | Library ready | Live Lua heap |",
             "| --- | ---: | ---: | ---: |"]
    for key, label in labels.items():
        rows = samples[key]
        if len(rows) != RUNS or any(len(row) != 3 or not all(math.isfinite(x) and x > 0 for x in row)
                                    or row[1] < row[0] for row in rows):
            raise ValueError(f"Invalid or incomplete timing data for {key}")
        ui, library, heap = map(statistics.median, zip(*rows))
        lines.append(f"| {label} | {ui:.2f} ms | {library:.2f} ms | {heap:.3f} MiB |")
    return "\n".join(lines)


def main():
    if platform.system() != "Darwin" or platform.machine() != "arm64":
        raise RuntimeError("This benchmark requires macOS ARM64")
    tmp = Path(os.environ["RUNNER_TEMP"])
    out = tmp / "nagi-results"
    out.mkdir()
    suite, cyber = ROOT / "vendor/suite", ROOT / "vendor/cyberui"
    plugin = ROOT / "nagi.koplugin"
    reader, build = install_reader(tmp)
    version = re.search(r'version\s*=\s*"([\d.]+)"', (plugin / "_meta.lua").read_text())[1]
    labels = {"stock": "Stock KOReader", "cyberui": "CyberUI 1.7.1", "current": f"Nagi {version}"}
    commits = {key: subprocess.check_output(["git", "-C", directory, "rev-parse", "HEAD"],
                                            text=True).strip()
               for key, directory in (("nagi", ROOT), ("benchmark", suite), ("cyberui", cyber))}
    metadata = {"commits": commits, "reader": build, "runs_per_stack": RUNS, "macos": platform.mac_ver()[0],
                "columns": ["first_screen_ms", "library_ready_ms", "live_lua_heap_mib"]}
    (out / "metadata.json").write_text(json.dumps(metadata, indent=2))
    report = [f"## Nagi {version} · `{commits['nagi'][:12]}`",
              f"KOReader `{build['revision']}` on macOS ARM64. Medians of {RUNS} measured launches "
              "per stack after one excluded setup launch. Each stack uses its own profile."]
    for size in CORPORA:
        folder = tmp / f"run-{size}"
        subprocess.run([sys.executable, ROOT / "benchmark/compare.py", "--reader", reader,
                        "--suite", suite, "--cyberui", cyber, "--nagi", plugin,
                        "--books", str(size), "--runs", str(RUNS), "--out", folder], check=True)
        samples = json.loads((folder / "samples.json").read_text())
        report.extend([f"### {size:,} synthetic EPUBs", table(samples, labels)])
        (out / f"samples-{size}.json").write_text(json.dumps(samples, indent=2))
    report.append("Both time columns start at launch. Stock opens Files while the plugins open their "
                  "dashboards. Library routes differ. Treat small timing gaps (under 15%) cautiously. "
                  "The emulator does not measure battery life, native memory or e-ink refresh.")
    text = "\n\n".join(report) + "\n"
    (out / "summary.md").write_text(text)
    with Path(os.environ["GITHUB_STEP_SUMMARY"]).open("a") as f:
        f.write(text)


if __name__ == "__main__":
    main()
