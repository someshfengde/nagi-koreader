# Nagi user guide

[Install Nagi](../README.md#install) · [Power and battery](#power-and-battery) · [Troubleshooting](#troubleshooting) · [Update or remove](#updating-or-removing-nagi)

## Quick settings

Swipe down from the top tenth of Home, Library or a book. Swipe up, tap below the panel, or tap the close button or bottom chevron to dismiss.

- **Current book** · The strip below the clock shows your title and progress. Tap it from Home or Library to resume. Inside a book, tap it to preview pages and jump to one. KOReader generates previews when you open the page browser.
- **Edit shortcut** · Change the bottom-left tile. Home and Library share a choice of Power mode, Timer, Games or History. In a book, choose Go to page, Find in book, History or Book details. Each choice is saved separately. [See the shortcut picker](shortcut-picker.png).
- **Light** · Tap a bar, drag and release, or use the minus and plus buttons. Brightness uses the device’s range. Warmth uses a percentage. Only supported controls appear.
- **In a book** · Choose Home to save your place and return to Nagi. Chapters, Bookmarks and the default Go to page tile open the corresponding KOReader views.
- **On Home or in Library** · Jump to Home, Library, Search or Power mode.
- **Anywhere in the panel** · Switch between Night mode and Day mode, or choose KOReader to open the regular menu.

Turn off **Tools → Nagi pull-down menu** to restore the previous swipe behavior. This setting is useful if you already have another menu plugin or a custom gesture.

## Return from a book

Tap **‹ Home** in the lower left of the Nagi reading bar. On a mirrored interface the label moves to the right. The shortcut occupies the label area, so a corner gesture there now returns home. The rest of the footer keeps its usual controls.

If you use a different footer, open the reader menu at the top and choose **Tools → Nagi Home**. When **Open Nagi at startup** is on, you can also tap the house in the top menu. Tap your current book on Home to resume.

## Reading shortcuts

Tap **Menu** beside **‹ Home**. Choose **Table of contents**, **Bookmarks** or **Go to page** to open KOReader’s corresponding view. Choose **Back to reading** to dismiss the shortcuts without leaving your book.

If space is tight, Nagi keeps Home and hides Menu. You can still use **Tools → Reading shortcuts** in the top menu, even with the footer turned off.

## First launch

Open **Tools → Nagi** from KOReader’s file browser. You can try the dashboard without changing what opens at startup. To get back to the browser, use **Library → Files**.

| In the file browser’s Tools menu | What it does |
| --- | --- |
| Open Nagi at startup | Opens Nagi over the file browser. Turn it off to restore your previous startup choice. |
| Nagi greeting | Sets the name next to the mountain. Save an empty name for a plain greeting. |
| Nagi reading bars | Saves your existing bar settings and applies the Nagi preset. Open a book to see it. |
| Nagi power mode | Changes how Nagi loads covers, updates the clock and samples battery levels. |

## Find a book

The current book has its own spot above the shelf. Swipe the shelf or tap its arrows to browse the other books, four at a time. **Library** lists seven books per page. **History** and **Collections** open KOReader’s own views.

Nagi shows EPUB, MOBI and PDF files directly inside KOReader’s home folder, newest modification first. It skips hidden files and subfolders. If no home folder is configured, Nagi tries `/mnt/us/Books`. If that directory is missing, it tries `/mnt/us/documents`. Use **Library → Files** to browse other locations.

Nagi saves the home folder path, timestamps and sorted filenames locally in `cache/nagi-order-v1.dat` under KOReader’s data folder. It checks the folder and filenames on each scan. Editing a book in place can leave its position unchanged for up to an hour. To force a fresh scan, exit KOReader and delete that cache file. You can also remove it when uninstalling.

Choose **Search → Search on Kindle** to search locally, or **Pick a book for me** for a random suggestion from the shelf. Optional third-party search plugins have their own settings and network behavior.

## Reading and breaks

For reflowable books in page mode, Nagi uses a 30 px title and clock above the page. The previous 20 px preset updates automatically on restart. Other custom sizes stay in place. To adjust it later, use KOReader’s **Alt status bar → Font size**.

**Reading bars** use KOReader’s native layout. The top bar targets paginated, reflowable books such as EPUB. Fixed-layout PDFs and continuous scrolling behave differently. The bottom bar can show a chapter name when the book provides a table of contents.

**Timer** uses KOReader’s Read timer plugin. Pick 5, 15, 25 or 45 minutes, or adjust the time one minute at a time. Start the timer, then open your book. Return to Timer to stop it.

**Games** saves a round when you leave it. In Mini Sudoku, use each number once per row, column and two-by-two box. In Lanterns, tapping a light toggles its neighbors too. In Crest Pairs, match the hidden symbols.

## Power and battery

Tap the battery percentage on Home. Balanced is the default.

| Mode | First cover request | Gap between requests | Extra thumbnails | Page-turn sampling interval |
| --- | ---: | ---: | ---: | ---: |
| Balanced | 100 ms | 55 ms | 4 | 5 min |
| Power save | Text only | — | 0 | 15 min |
| Performance | 15 ms | 15 ms | 12 | 5 min |

These delays control when Nagi requests images. Decoding and display take additional time. Nagi cancels queued cover work when you leave Home or suspend the device. It releases thumbnails on rotation and close. Power save leaves the idle clock at the last interaction time. Active timers and games still keep time.

### Reading the charts

- **Seven days** sums time by the local day each page record started. The last point is today. KOReader may commit recent activity when you close a book.
- **Battery** connects readings from the last 24 hours, including charging. Home scales the line to the observed range. Stats uses a fixed 0–100% range. A line across a gap does not tell you exactly when the battery changed.
- Nagi reads KOReader’s local statistics database through a query-only connection. It keeps up to 336 local battery samples, pruning readings older than seven days as samples arrive. The dashboard adds no wake alarms.

To compare modes, start unplugged. Keep the book, brightness, Wi-Fi state and session length the same. Compare several sessions and record sleep separately from reading.

## Troubleshooting

| Symptom | What to check |
| --- | --- |
| Nagi is missing from Tools | Return to the file browser. Check Plugin management and the folder path. The ZIP should unpack to one `nagi.koplugin` directory containing `main.lua` and `_meta.lua`. Restart KOReader. |
| A notice covers Home after installation | Wait for KOReader’s first-run book cache message to disappear or dismiss it. |
| A book is missing | Check the home folder, file extension and current book above the shelf. Use Files for subfolders. |
| All covers are text | Switch from Power save to Balanced. Some documents have no cover image. |
| The weekly line is empty | Enable Reading statistics, read for a few minutes, close the book and reopen Stats. A missing database and a zero-minute week display differently. |
| The timer cannot start | Enable Read timer in KOReader’s Plugin management and restart. |
| Another dashboard opens | Choose one startup dashboard. Nagi works without SimpleUI. |

Still stuck? [Report a bug](https://github.com/someshfengde/nagi-koreader/issues/new?template=bug.yml). Remove account details and personal file paths from screenshots or logs.

## Updating or removing Nagi

**Update** by exiting KOReader, moving the old `nagi.koplugin` folder outside `plugins`, then following the [install steps](../README.md#install). Keep the previous folder until the new version opens. To roll back, exit KOReader and swap the folders back.

**Remove** by turning off **Nagi reading bars** if enabled, then **Open Nagi at startup**. Restoring the bars also reverts any changes you made to those settings while the preset was active. Exit KOReader and move the plugin folder outside `plugins`. Your saved Nagi preferences and game progress remain on the device.
