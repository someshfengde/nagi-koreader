# Nagi for KOReader

A Kindle dashboard with a four-book shelf, a reading timer, and a week of reading activity. An optional reading preset puts the book title, clock and battery at the top of the page, with a thin progress line, chapter, page count and percentage at the bottom.

[Download Nagi 3.5](https://github.com/someshfengde/nagi-koreader/releases/latest/download/nagi.koplugin.zip) · [Release notes](https://github.com/someshfengde/nagi-koreader/releases/latest)

<img src="docs/home.png" width="46%" alt="Home with a book in progress, four covers, reading minutes and a battery trend"> <img src="docs/stats.png" width="46%" alt="Seven days of reading minutes and battery readings from the last 24 hours">

<img src="docs/landscape.png" width="93%" alt="Landscape dashboard with titles beside the covers and a centered clock">

*Simulated displays using sample data. Fonts and spacing vary by device.*

## Performance

[See the comparison with stock KOReader and CyberUI](benchmark/README.md) for measured launch times, memory use, the two synthetic libraries and reproduction steps. Nagi works without SimpleUI. Its optional dashboard delays building the hidden KOReader file list until you need it. **Library → Files** opens the native browser.

## Install

1. Start with a Kindle that already runs KOReader. Exit KOReader and connect the Kindle over USB.
2. Extract the release ZIP. Copy the entire `nagi.koplugin` folder into `koreader/plugins/` on the Kindle. Check that `koreader/plugins/nagi.koplugin/main.lua` exists. For upgrades, move the previous folder outside `plugins` first.
3. Eject the Kindle, start KOReader and open **Tools → Nagi** from the file browser. Check Plugin management if the entry is missing.

The dashboard and reading bars are separate choices. From the file browser's Tools menu, choose **Open Nagi at startup**, **Nagi greeting** or **Nagi reading bars**. The bars take effect the next time you open a book. The header targets paginated, reflowable books such as EPUB. PDFs keep their own page layout. The clock updates with page redraws.

## Power modes

Tap the **battery percentage** on the dashboard or open **Tools → Nagi power mode** from the file browser. The selection is saved locally. Balanced is the default.

| Mode | Covers kept beyond the visible shelf | When to use it |
| --- | --- | --- |
| Balanced | Up to 4 | Everyday reading and switching between two shelves |
| Power save | None. Uses text covers throughout | Long reading sessions, low battery or low memory |
| Performance | Up to 12 | Frequent browsing with more memory available |

Performance schedules the first visible cover after 15 ms and spaces subsequent requests by 15 ms. Balanced waits 100 ms and spaces requests by 55 ms, giving you more time to swipe past a shelf. These are scheduling delays. Actual image load times vary.

Power save refreshes the idle clock on interaction. The reading timer and active games still track time. During page turns the battery sampling interval increases from five to fifteen minutes. All modes cancel queued covers when leaving home or suspending and release thumbnails on rotation or close. Nagi does not change CPU frequencies, Wi-Fi, SSH or system sleep settings.

<img src="docs/power.png" width="35%" alt="Mode selection with Balanced active">

### How to check performance

The test suite counts cover requests on a 16-book fixture. It starts on shelf 1, visits 2, 3 and 4, then returns through 3, 2 and 1. It excludes the current book. The uncached algorithm needs 28 requests. The limits are 24 for Balanced, 16 for Performance and zero for Power save. Tests also check for pending work during suspend and double releases. These are work counts, not measurements of battery life.

For a battery comparison, use the same brightness, connection state, book and reading duration in each mode. Start unplugged and compare several sessions. Keep suspended time separate from active reading. The battery graph includes charging and can have long gaps.

The [KOReader UI benchmark](https://github.com/d1-m4ss/kindle_benchmark) informed the separation of startup, navigation and memory costs. Its emulator results do not measure Nagi on Kindle hardware.

## Using Nagi

- Tap the current book to continue. Swipe across the shelf to change pages. Nagi lists EPUB, MOBI and PDF files directly in KOReader's home folder, newest first. If there is no configured folder it tries `/mnt/us/Books`, then `/mnt/us/documents`. Use **Library → Files** for other folders.
- Tap the chart strip or **Stats**. The line shows minutes by local day from the Reading statistics plugin. The filled dot marks today. Sessions count toward the day each page record started. Unsaved reading time may appear after closing the book.
- The battery chart connects observed levels over the last 24 hours, including charging. The small chart scales to the observed range. The detail chart spans 0–100%. Gaps between samples are estimates. No background polling or wake alarm is added.
- **Timer** uses KOReader's Read timer plugin. **Games** includes Mini Sudoku, Lanterns and Crest Pairs.

## Restore your setup

Turn off **Nagi reading bars** to restore the saved header and footer preferences. This also reverts edits made to those preferences while the preset was active. Turn off **Open Nagi at startup** before removing the plugin. Exit KOReader and move `nagi.koplugin` out of the plugins folder. Settings and game progress remain on the device.

## Privacy and testing

Reading totals come from a local, query-only SQLite connection. Nagi stores up to 336 timestamped battery readings for up to seven days, pruned when new readings arrive. Charts stay on the device. Optional search integrations use their own plugins.

Targeted at portrait and landscape Kindle displays with KOReader v2026.07.2. Lua tests ran on a Kindle with simulated UI events. Physical touchscreen layout and other firmware versions remain unverified.

## Verify a change

[![Verify Nagi](https://github.com/someshfengde/nagi-koreader/actions/workflows/verify.yml/badge.svg)](https://github.com/someshfengde/nagi-koreader/actions/workflows/verify.yml)

Run this from the repository root with Python 3.9+ and LuaJIT, Lua 5.1, or uv installed.

```sh
python3 verify.py
```

The command runs the test suite and builds `dist/nagi.koplugin.zip` only after it passes. Set `LUA` to choose an interpreter. If only uv is available, the first run downloads Lupa for Lua 5.1. No Kindle, account or personal data is needed.

- GitHub Actions runs Lua 5.1 and LuaJIT on pushes and pull requests. Use **Actions → Verify Nagi → Run workflow** to retest manually.
- Tests exercise the dashboard, reading preset and restore, page swipes, timer, games, suspend and resume, database errors and battery sample limits. They check the weekly line at six screen sizes using simulated paint calls, including clock alignment and touch targets after rotation.
- When changing a control, update the tap tests in `tests/smoke.lua`. When adding a runtime file, include it in `FILES` in `verify.py`. The ZIP check rejects unexpected entries.
- Before releasing, check physical touch targets, e-ink refresh and font fit on a Kindle. Open an EPUB, turn a page, resume from sleep and confirm that the dashboard still opens.
