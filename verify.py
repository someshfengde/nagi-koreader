"""Run from any directory with python3 verify.py. No Kindle required."""
import hashlib
import os
from pathlib import Path
import shutil
import subprocess
import sys
import zipfile

ROOT = Path(__file__).resolve().parent
PLUGIN = ROOT / "nagi.koplugin"
DIST = ROOT / "dist"
ARCHIVE = DIST / "nagi.koplugin.zip"
FILES = ("_meta.lua", "main.lua")


def run_tests():
    script = ROOT / "tests/smoke.lua"
    lua = os.getenv("LUA") or shutil.which("luajit") or shutil.which("lua5.1")
    if lua:
        subprocess.run([lua, str(script)], cwd=PLUGIN, check=True, timeout=60)
        return
    try:
        from lupa.lua51 import LuaRuntime
    except ImportError:
        if shutil.which("uv"):
            subprocess.run(["uv", "run", "--no-project", "--with", "lupa==2.9",
                            "python", "-c", "from lupa.lua51 import LuaRuntime; "
                            "LuaRuntime().execute(open('../tests/smoke.lua', encoding='utf8').read())"],
                           cwd=PLUGIN, check=True, timeout=90)
            return
        sys.exit("Install LuaJIT or Lua 5.1, or run with uv and lupa.")
    os.chdir(PLUGIN)
    LuaRuntime().execute(script.read_text(encoding="utf8"))


def package():
    payload = {}
    for name in FILES:
        path = PLUGIN / name
        if path.is_symlink() or not path.is_file():
            sys.exit(f"Expected a regular plugin file: {name}")
        payload[f"{PLUGIN.name}/{name}"] = path.read_bytes()
    DIST.mkdir(exist_ok=True)
    with zipfile.ZipFile(ARCHIVE, "w") as archive:
        for name, data in payload.items():
            info = zipfile.ZipInfo(name)
            info.external_attr = 0o100644 << 16
            archive.writestr(info, data, compress_type=zipfile.ZIP_DEFLATED)
    with zipfile.ZipFile(ARCHIVE) as archive:
        if archive.namelist() != list(payload) or archive.testzip():
            sys.exit("Bad ZIP or unexpected files")
        for name, data in payload.items():
            if archive.read(name) != data:
                sys.exit(f"ZIP mismatch: {name}")
    print(ARCHIVE, hashlib.sha256(ARCHIVE.read_bytes()).hexdigest())


if __name__ == "__main__":
    ARCHIVE.unlink(missing_ok=True)
    run_tests()
    subprocess.run([sys.executable, ROOT / "tests/docs.py"], check=True)
    report = subprocess.check_output(
        [sys.executable, ROOT / "benchmark/report.py"], text=True)
    if report.strip() not in (ROOT / "benchmark/README.md").read_text(encoding="utf8"):
        sys.exit("Published benchmark tables differ from the saved samples")
    if report.strip().split("\n\n")[-1] not in (ROOT / "README.md").read_text(encoding="utf8"):
        sys.exit("README performance table differs from the saved samples")
    print("Both READMEs match the saved benchmark samples.")
    package()
