# Nagi 3.6.0 startup results

The first screen includes four shelf entries and a complete index of the generated books. On repeat launches, Nagi checks directory membership against its saved order so it can skip per-book metadata lookups and sorting. The native file browser builds its own list when you open Files.

### 50 generated EPUBs

| Interface | First screen | Library ready | Live Lua heap |
| --- | ---: | ---: | ---: |
| Stock KOReader | 338.63 ms | 392.66 ms | 9.238 MiB |
| CyberUI 1.7.1 | 323.83 ms | 368.13 ms | 9.187 MiB |
| Nagi 3.6.0 | 320.15 ms | 366.56 ms | 8.506 MiB |

### 2,000 generated EPUBs

| Interface | First screen | Library ready | Live Lua heap |
| --- | ---: | ---: | ---: |
| Stock KOReader | 426.53 ms | 611.64 ms | 11.336 MiB |
| CyberUI 1.7.1 | 333.77 ms | 406.51 ms | 10.385 MiB |
| Nagi 3.6.0 | 333.72 ms | 379.01 ms | 9.130 MiB |

Each row shows the median of 15 measured launches after one excluded setup launch. All 90 measurements shown passed. Nagi failed the immediate readiness check on the excluded setup launch in both profiles. A fresh KOReader profile can display a book cache notice. These results describe repeat launches with an existing shelf cache. The local run also rotated in the previous release as a control. Only the latest Nagi release is shown.

Treat differences below 15% as noise following the [upstream study](https://github.com/d1-m4ss/kindle_benchmark/tree/b3f8edc14968487d63a64ef3bf2f9447b9b100b9).

The two time columns start at process launch. Each interface follows its own route to a library, and stock starts with its browser already visible. Library ready is **not** a measure of the time between tapping a book and reading it. Only the live Lua heap is included in memory figures. These results do not measure physical e-ink refresh speed or battery life.

[50-book samples](samples-50.json) · [2,000-book samples](samples-2000.json). Run `python3 benchmark/report.py` from the checkout to recalculate the tables.

## GitHub Actions

[Benchmark Nagi](https://github.com/someshfengde/nagi-koreader/actions/workflows/benchmark.yml) runs on stable release publication or via **Run workflow**. The job summary shows both tables. Download the artifact within 30 days for samples, source revisions and the KOReader archive digest. If the pinned nightly expires, the job reports the replacement and uses it for every interface. Compare stacks within the same run.

## Reproduce the comparison

This is an independent adaptation of the **startup** profile from [d1-m4ss/kindle_benchmark](https://github.com/d1-m4ss/kindle_benchmark/tree/b3f8edc14968487d63a64ef3bf2f9447b9b100b9). It adds a Nagi adapter to a temporary copy of the upstream harness. It does not run the upstream validation campaign, real-library suite, or energy tests.

## Requirements

- Python 3 with Pillow for the upstream EPUB generator, Git, a macOS ARM64 machine and a trusted KOReader build that supports headless SDL. Use a dedicated unmodified application copy including its stock plugins. Point `READER` to the directory containing `luajit` and `reader.lua`. For the measured run this was `KOReader.app/Contents/koreader` from the official [KOReader OTA builds](https://github.com/koreader/koreader/releases/tag/ota), revision `v2026.07.2-474-gf2b9777` (2026-12-31). The nightly archive rotates. A different revision requires a new baseline for all stacks.
- Run in an empty working directory. Set `KIT` to this directory of scripts and `NAGI` to the current checkout's `nagi.koplugin` folder. Use absolute paths. Review third-party code before execution. No personal books, credentials or device access are needed.

```sh
git clone https://github.com/d1-m4ss/kindle_benchmark.git suite
git -C suite checkout --detach b3f8edc14968487d63a64ef3bf2f9447b9b100b9
git clone https://github.com/EmirErtorer/CyberUI.koplugin.git cyber
git -C cyber checkout --detach 2f1a11f7868b4e3cd36b53abed7b2b5bc2727b73

for count in 50 2000; do
  python3 "$KIT/compare.py" --suite suite --reader "$READER" \
    --cyberui cyber --nagi "$NAGI" --runs 15 \
    --books "$count" --out "run-$count"
done
```

## Method and limits

Each run generates a flat synthetic library. Each stack uses an isolated profile, one excluded setup launch and 15 measured process launches with rotating order. The display is 1236 × 1648, 300 DPI, headless SDL. Each measured run must pass startup, plugin and screen checks. A fresh profile's setup may encounter a CoverBrowser notice. Review the logs if this persists. The printed medians and `samples.json` contain, in order:

1. Milliseconds from process launch to the harness's UI-ready marker. Stock opens its file manager. CyberUI and Nagi open their dashboard. Deferred art, statistics and inactive views need not be populated yet.
2. Milliseconds **from the same process launch** through the homepage-to-library and library-render checks. Stock reinitializes its chooser twice, CyberUI opens its library and rebuilds its library screen, and Nagi opens its library and rebuilds the first seven rows from its current shelf index. This compares each stack's own workflow and content density. It does not time a tap or a page turn.
3. Live Lua heap in MiB after forced garbage collection following the library test. This excludes native allocations.

The procedure does not measure Kindle hardware, battery runtime, book opening, idle drain, or the cost of later opening the native file manager. Treat small timing differences cautiously. Avoid publishing raw per-process logs or result objects as they contain absolute filesystem paths.
