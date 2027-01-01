"""Headless KOReader startup probe. See README for the dependencies and scope."""
import argparse
import json
import os
from pathlib import Path
import shutil
import statistics
import subprocess
import sys
import threading
import time

HERE = Path(__file__).resolve().parent


def install_adapter(suite, dest):
    shutil.copytree(suite / "plugins_source/benchmark", dest)
    p = dest / "adapters.lua"
    text = p.read_text()
    marker = "local function backend_for(config_name)"
    if text.count(marker) != 1:
        raise RuntimeError("Unexpected adapter interface. Check the suite revision.")
    text = text.replace(marker, (HERE / "nagi_adapter.lua").read_text() + "\n" + marker +
                        '\n    if config_name:find("nagi",1,true) then return NagiAdapter end')
    p.write_text(text)


def probe(args, name, source, index):
    folder = args.out / name
    books = args.out / "flat" / f"books_{args.books}"
    plugin = {"stock": "", "cyberui": "cyberui"}.get(name, "nagi")
    if not index:
        for sub in ["plugins", "settings", "tmp"]:
            (folder / sub).mkdir(parents=True)
        (folder / "plugins/benchmark.koplugin").symlink_to(args.out / "harness")
        if plugin:
            (folder / f"plugins/{plugin}.koplugin").symlink_to(source.resolve())
        initial = "cyberui" if name == "cyberui" else "filemanager"
        path = json.dumps(str(books), ensure_ascii=False)
        (folder / "settings.reader.lua").write_text(
            f'return {{ home_dir={path},lastdir={path},start_with="{initial}",nagi_start=true,plugins_disabled={{}} }}')
        (folder / "settings/cyberui.lua").write_text("return {update_auto=false}")
    result_path = folder / f"{index}.json"
    env = dict(HOME=folder, TMPDIR=folder / "tmp", PATH="/usr/bin:/bin:/usr/sbin:/sbin",
               LANG="en_US.UTF-8", SDL_VIDEO_DRIVER="dummy", SDL_VIDEODRIVER="dummy",
               KO_HOME=folder, EMULATE_READER_W="1236", EMULATE_READER_H="1648",
               EMULATE_READER_DPI="300", EMULATE_BW_SCREEN="1", BENCHMARK_ENABLE="1",
               BENCHMARK_CONFIG=("nagi_" + name if plugin == "nagi" else name),
               BENCHMARK_PROFILE="startup", BENCHMARK_MODE="cold", BENCHMARK_LIBRARY_DIR=books,
               BENCHMARK_OUTPUT_FILE=result_path, BENCHMARK_WARMUP_COUNT="0",
               BENCHMARK_MEASURE_COUNT="1", BENCHMARK_BOOK_COUNT=str(args.books),
               BENCHMARK_DATASET_MODE="flat", BENCHMARK_EXPECTED_PLUGINS=plugin)
    times = {}
    start = time.monotonic()
    proc = subprocess.Popen(["./luajit", "reader.lua", str(books)], cwd=args.reader,
                            env=env, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)
    timer = threading.Timer(30, proc.kill)
    timer.start()
    try:
        with (folder / f"{index}.log").open("w") as log:
            for line in proc.stdout:
                for key in ["BENCHMARK_UI_READY", "BENCHMARK_LIBRARY_READY"]:
                    if f"[{key}]" in line:
                        times[key] = round((time.monotonic() - start) * 1000, 2)
                log.write(line)
        proc.wait()
    finally:
        timer.cancel()
    result = json.loads(result_path.read_text())
    if not index:  # Fresh homes may display the CoverBrowser setup notice.
        print(name, "setup (excluded)", result["run_status"])
        return
    widget = {"stock": "filemanager", "cyberui": "cyberui_home"}.get(name, "nagi_home")
    if (proc.returncode or result["run_status"] != "PASS" or result["screen_size"] != {"w": 1236, "h": 1648}
            or result["startup_ready_assertion"]["startup_widget"] != widget
            or result["plugin_load_assertion"]["status"] != "PASS"):
        raise RuntimeError(f"Incorrect run, inspect {result_path}")
    heap = result["memory_checkpoints"]["post_library_render_idle"]["forced_gc_live_heap_kb"]
    return [times["BENCHMARK_UI_READY"], times["BENCHMARK_LIBRARY_READY"], round(heap / 1024, 3)]


def main():
    ap = argparse.ArgumentParser(description=__doc__)
    for key in ("suite", "reader", "cyberui", "nagi", "out"):
        ap.add_argument("--" + key, type=Path, required=True)
    ap.add_argument("--previous", type=Path)
    ap.add_argument("--books", type=int, choices=[50, 2000], default=50)
    ap.add_argument("--runs", type=int, default=15, help="Measured launches per stack, excluding setup")
    args = ap.parse_args()
    if args.runs < 1:
        ap.error("--runs must be positive")
    args.out = args.out.resolve()
    args.out.mkdir(parents=True, exist_ok=False)
    install_adapter(args.suite, args.out / "harness")
    subprocess.run([sys.executable, args.suite / "scripts/generate_library.py",
                    args.out, "flat", str(args.books)], check=True)
    sources = {"stock": None, "cyberui": args.cyberui}
    if args.previous:
        sources["previous"] = args.previous
    sources["current"] = args.nagi
    names = list(sources)
    samples = {n: [] for n in names}
    for i in range(args.runs + 1):
        pivot = i % len(names)
        for name in names[pivot:] + names[:pivot]:
            point = probe(args, name, sources[name], i)
            if point:
                samples[name].append(point)
    (args.out / "samples.json").write_text(json.dumps(samples, indent=2))
    print("Median startup ms / library-ready ms / live Lua heap MiB")
    for name, rows in samples.items():
        print(name, *(statistics.median(values) for values in zip(*rows)))


if __name__ == "__main__":
    main()
