# Working on Nagi

[Report a bug](https://github.com/someshfengde/nagi-koreader/issues/new?template=bug.yml) · [Suggest a feature](https://github.com/someshfengde/nagi-koreader/issues/new?template=feature.yml) · [User guide](docs/guide.md)

Reports from physical Kindles help cover what the emulator misses. Include the model, KOReader and Nagi versions, orientation and power mode. Describe what you tapped and what appeared. Use a sample book if possible. Redact private paths, account details and credentials.

## Run the checks

From the repository root, use Python 3.9+ with LuaJIT, Lua 5.1 or uv.

```sh
python3 verify.py
```

Set `LUA` to choose an interpreter. If only uv is available, it downloads Lupa on first use. No Kindle or account is required. A successful run creates `dist/nagi.koplugin.zip`. [GitHub Actions](https://github.com/someshfengde/nagi-koreader/actions/workflows/verify.yml) tests both Lua runtimes on pushes and pull requests.

| Change | Where to look |
| --- | --- |
| UI, gestures, data or startup | [main.lua](nagi.koplugin/main.lua) |
| Plugin version and description | [_meta.lua](nagi.koplugin/_meta.lua) |
| Simulated interactions and resource checks | [tests/smoke.lua](tests/smoke.lua) |
| Build and packaged file list | [verify.py](verify.py) |
| Startup and memory measurements | [Benchmark instructions](benchmark/README.md) |

The standard checks recalculate archived results. To measure new performance, rerun the benchmark with the same comparison builds. Keep raw logs local because they include absolute paths.

## When changing behavior

1. Add a regression case in `tests/smoke.lua`. Cover both orientations for layout changes. Check keyboard-free navigation and a return path to Files.
2. For power changes, verify that suspend cancels queued work and that closing releases buffers. The shelf test opens four pages and returns to the first. It counts 24 cover requests in Balanced, 16 in Performance and zero in Power save.
3. Include new runtime files in `FILES` in `verify.py`. Keep local settings, books, tokens and test fixtures outside the release ZIP.
4. Explain what you tested and which checks are still pending. For device testing, open an EPUB, turn a page, suspend, resume and return to the dashboard. Check text fit, e-ink refresh and touch targets.
