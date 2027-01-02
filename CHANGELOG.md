# Nagi release history

[Download the latest plugin ZIP](https://github.com/someshfengde/nagi-koreader/releases/latest/download/nagi.koplugin.zip) · [Upgrade instructions](docs/guide.md#updating-or-removing-nagi)

## [3.9.0](https://github.com/someshfengde/nagi-koreader/releases/tag/v3.9.0)

- Tap the current book in Quick settings to resume from the shelf or preview pages while reading.
- Choose a favorite shortcut for the reader and a separate one for Home and Library.

## [3.8.0](https://github.com/someshfengde/nagi-koreader/releases/tag/v3.8.0)

- Swipe down from the top edge for quick settings on Home, in Library and inside books.
- Adjust brightness and warmth on supported devices. Dragging applies a single change on release.
- Keep native top taps and restore the original swipe through Tools.

## [3.7.0](https://github.com/someshfengde/nagi-koreader/releases/tag/v3.7.0)

- Outline Home and Menu in the reading bar so they stand apart from the chapter title.
- Open chapters, bookmarks and page navigation from Menu or **Tools → Reading shortcuts**.
- Preserve Home when space is limited and restore the buttons after KOReader rebuilds the footer.

## [3.6.2](https://github.com/someshfengde/nagi-koreader/releases/tag/v3.6.2)

- Increase the title and clock from 20 to 30 px in portrait and landscape.
- Upgrade the old reading bar preset once. Keep custom sizes and the original settings backup.

## [3.6.1](https://github.com/someshfengde/nagi-koreader/releases/tag/v3.6.1)

- Return to the shelf with **‹ Home** in the Nagi reading bar or **Tools → Nagi Home** inside a book.
- Show a house in place of the folder icon when the reader returns to Nagi by default.

## [3.6.0](https://github.com/someshfengde/nagi-koreader/releases/tag/v3.6.0)

- Reuse the shelf order on repeat launches while checking for new, renamed and removed books.
- Rebuild automatically if the local cache expires or fails validation.
- Run the startup comparison on GitHub Actions for each stable release and show all screenshots in the README.

## [3.5.0](https://github.com/someshfengde/nagi-koreader/releases/tag/v3.5.0)

- Deferred building the hidden file browser and loading weekly statistics until needed.
- Reused CoverBrowser thumbnails while preserving custom covers.
- Added a safe startup fallback after removing SimpleUI and [reproducible performance comparisons](benchmark/README.md).

## [3.4.0](https://github.com/someshfengde/nagi-koreader/releases/tag/v3.4.0)

- Added Balanced, Power save and Performance modes.
- Limited thumbnail memory and canceled pending cover work during sleep.

## [3.3.0](https://github.com/someshfengde/nagi-koreader/releases/tag/v3.3.0)

- Centered the clock and added a battery gauge.
- Placed titles beside covers in landscape and tested touch regions after rotation.

## [3.2.0](https://github.com/someshfengde/nagi-koreader/releases/tag/v3.2.0)

- Switched weekly activity to a line chart and distinguished unavailable statistics from zero reading time.
- Added automated tests and ZIP verification for Lua 5.1 and LuaJIT.

## [3.1.0](https://github.com/someshfengde/nagi-koreader/releases/tag/v3.1.0)

- First public release with a bookshelf, reading bars, weekly activity, battery history, timer and three puzzles.
