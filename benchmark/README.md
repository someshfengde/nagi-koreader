# Nagi 3.5 startup results

With 2,000 generated EPUBs, Nagi 3.5 reached its dashboard 23% sooner than 3.4. It retained 16.5% less Lua heap than CyberUI after the library check. The first screen took 6.51 ms longer than CyberUI. The library check finished 44.47 ms earlier. Both timing differences fall within the [upstream benchmark's 15% noise threshold](https://github.com/d1-m4ss/kindle_benchmark).

Nagi 3.5 delays building the hidden native file list until it is needed, checks the existing cover cache before decoding a book and schedules reading statistics after showing the dashboard. The file browser still has to do its own work when opened.

### 50 generated EPUBs

| Interface | First screen | Library ready | Live Lua heap |
| --- | ---: | ---: | ---: |
| Stock KOReader | 349.85 ms | 402.94 ms | 9.246 MiB |
| CyberUI 1.6.2 | 333.30 ms | 406.38 ms | 9.671 MiB |
| Nagi 3.4 | 363.42 ms | 403.34 ms | 9.093 MiB |
| Nagi 3.5 | 339.37 ms | 382.57 ms | 8.526 MiB |

### 2,000 generated EPUBs

| Interface | First screen | Library ready | Live Lua heap |
| --- | ---: | ---: | ---: |
| Stock KOReader | 433.79 ms | 616.70 ms | 11.463 MiB |
| CyberUI 1.6.2 | 341.97 ms | 442.47 ms | 10.794 MiB |
| Nagi 3.4 | 451.54 ms | 487.86 ms | 11.426 MiB |
| Nagi 3.5 | 348.48 ms | 398.00 ms | 9.014 MiB |

Values are medians across nine measured launches per configuration and library size. All 72 measured launches passed. Each configuration also had one excluded setup launch per size. A first-run KOReader cache notification covered Nagi during setup and prevented immediate readiness. These timings describe launches after setup. The synthetic libraries are different from the 2,692-book corpus used in the upstream study.

The two time columns start at process launch. Each interface follows its own route to a library, and stock starts with its browser already visible. Library ready is **not** a measure of the time between tapping a book and reading it. Only the live Lua heap is included in memory figures. These results do not measure physical e-ink refresh speed or battery life.

[50-book samples](samples-50.json) · [2,000-book samples](samples-2000.json). Run `python3 benchmark/report.py` from the checkout to recalculate the tables.

## Reproduce the comparison

This is an independent adaptation of the **startup** profile from [d1-m4ss/kindle_benchmark](https://github.com/d1-m4ss/kindle_benchmark/tree/b3f8edc14968487d63a64ef3bf2f9447b9b100b9). It adds a Nagi adapter to a temporary copy of the upstream harness. It does not run the upstream validation campaign, real-library suite, or energy tests.

## Requirements

- Python 3 with Pillow for the upstream EPUB generator, Git, a macOS ARM64 machine and a trusted KOReader build that supports headless SDL. Use a dedicated unmodified application copy including its stock plugins. Point `READER` to the directory containing `luajit` and `reader.lua`. For the measured run this was `KOReader.app/Contents/koreader` from the official [KOReader OTA builds](https://github.com/koreader/koreader/releases/tag/ota), revision `v2026.07.2-474-gf2b9777` (2026-12-31). The nightly archive rotates. A different revision requires a new baseline for all stacks.
- Run in an empty working directory. Set `KIT` to this directory of scripts and `NAGI` to the current checkout's `nagi.koplugin` folder. Use absolute paths. Review third-party code before execution. No personal books, credentials or device access are needed.

```sh
git clone https://github.com/d1-m4ss/kindle_benchmark.git suite
git -C suite checkout --detach b3f8edc14968487d63a64ef3bf2f9447b9b100b9
git clone https://github.com/EmirErtorer/CyberUI.koplugin.git cyber
git -C cyber checkout --detach 6462afb38f9719f3208c51c52452e373b07531f0
git clone --branch v3.4.0 --depth 1 https://github.com/someshfengde/nagi-koreader.git previous

for count in 50 2000; do
  python3 "$KIT/compare.py" --suite suite --reader "$READER" \
    --cyberui cyber --nagi "$NAGI" --previous previous/nagi.koplugin \
    --books "$count" --out "run-$count"
done
```

## Method and limits

Each run generates a flat synthetic library. Each stack uses an isolated profile, one excluded setup launch and nine measured process launches with rotating order. The display is 1236 × 1648, 300 DPI, headless SDL. Each measured run must pass startup, plugin and screen checks. A fresh profile's setup may encounter a CoverBrowser notice. Review the logs if this persists. The printed medians and `samples.json` contain, in order:

1. Milliseconds from process launch to the harness's UI-ready marker. Stock opens its file manager. CyberUI and Nagi open their dashboard. Deferred art, statistics and inactive views need not be populated yet.
2. Milliseconds **from the same process launch** through the homepage-to-library and library-render checks. Stock reinitializes its chooser twice, CyberUI opens its library and rebuilds its library screen, and Nagi opens its library and rebuilds the first seven rows from its current shelf index. This compares each stack's own workflow and content density. It does not time a tap or a page turn.
3. Live Lua heap in MiB after forced garbage collection following the library test. This excludes native allocations.

The procedure does not measure Kindle hardware, battery runtime, book opening, idle drain, or the cost of later opening the native file manager. Treat small timing differences cautiously. Avoid publishing raw per-process logs or result objects as they contain absolute filesystem paths.
