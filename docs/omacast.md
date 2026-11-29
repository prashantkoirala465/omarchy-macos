# OmaCast

OmaCast is a native macOS port of [oma-cast](https://github.com/typecraft-dev/oma-cast), Omarchy's
Raycast-style launcher. oma-cast's own JavaScript engine runs inside JavaScriptCore, so searching,
ranking, the calculator and emoji behave the same as on Linux. The window and the macOS features are
native Swift. It follows your theme live.

Open it with <kbd>⌘Space</kbd>, or from a script: `omacast toggle`.

## What you can type

| Type | Get |
|---|---|
| an app name | the app; the most-used ones rank first |
| `12*7+3`, `20% of 340`, `5 km in mi` | calculator, with units |
| `25$`, `€10`, `500 inr` | that amount in **your local currency**, at today's rate |
| `100 eur in usd` | any pair of 50+ currencies, rates updated daily |
| `clipboard` | Clipboard History |
| `emoji` | the emoji picker |
| `theme` | the theme switcher, with a preview |
| `notes`, `new note`, `search notes` | Notes |
| `pick color` | a magnifier that copies the hex code of any pixel |
| `lock`, `sleep`, `restart`… | system commands |
| anything else | search Google / DuckDuckGo |

### Local currency
A bare amount converts to the currency of your Mac's region (System Settings → General →
Language & Region). To choose one yourself:
```sh
defaults write local.omacast homeCurrency NPR    # then: omarchy-macos restart
```
Rates come from [open.er-api.com](https://www.exchangerate-api.com/docs/free) (free, no key). They
are cached in `~/.local/share/omacast/rates.json` and refreshed every 6 hours.

## Clipboard History
Records text, links, emails, colors, files and images as you copy them, and keeps them for a month.
Pinned entries are kept forever.
- <kbd>↩</kbd> pastes into the app you were using. This needs **Accessibility** for OmaCast.
- <kbd>⌘↩</kbd> copies it back.
- <kbd>⌘K</kbd> opens actions: pin, delete, open link.
- The type filter is at the top right.
- **Privacy:** copies that password managers mark as concealed or transient are never recorded
  ([nspasteboard.org](http://nspasteboard.org)). History is stored only on your Mac, in
  `~/.local/share/omacast/clipboard.json`.

## Notes
A floating notes window drawn in OmaCast's style. Make as many notes as you like. Each one is a
Markdown file in `~/.local/share/omacast/notes/`, saved while you type. The first line is the title.

| Keys | |
|---|---|
| <kbd>⌘N</kbd> | new note |
| <kbd>⌘P</kbd> | browse and search notes (type to filter, ↑↓, ↩ to open) |
| <kbd>⌘⌫</kbd> | delete (press twice in the browser) |
| <kbd>⌘[</kbd> / <kbd>⌘]</kbd> | previous / next note |
| <kbd>Esc</kbd> | hide (or leave the browser) |

The window stays on top on every workspace. Drag and resize it; it remembers where you put it.

## Keys

| Keys | |
|---|---|
| <kbd>↑</kbd> <kbd>↓</kbd> | move |
| <kbd>↩</kbd> | run the selected item |
| <kbd>⌘K</kbd> | actions for the selected item |
| <kbd>Tab</kbd> | fill in an argument (e.g. a search query) |
| <kbd>Esc</kbd> | back / close |
| <kbd>⌘⇧K</kbd> | about the selected item |

Ctrl shortcuts from oma-cast also work with ⌘.

## Command line
```sh
omacast toggle | show | hide
omacast emoji | theme | clipboard
omacast notes | new-note | search-notes
omacast pick-color
omacast 'query:25$'          # open with text typed in
```
