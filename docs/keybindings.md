# Keybindings

<kbd>⌥</kbd> is Option. <kbd>⌘ʳ</kbd> means the **right** Command key only; left ⌘ keeps its normal
macOS shortcuts. All window and workspace keys live in `~/.config/rift/config.toml`.

## Launcher and apps

| Keys | Action |
|---|---|
| <kbd>⌘Space</kbd> | OmaCast launcher |
| <kbd>⌘↩</kbd> | new terminal window (Alacritty), opened straight into its tile (`term-new`) |
| <kbd>⌘⇧↩</kbd> | new Chrome window |
| <kbd>⌘ʳT</kbd> / <kbd>⌘ʳB</kbd> / <kbd>⌘ʳZ</kbd> / <kbd>⌘ʳN</kbd> / <kbd>⌘ʳE</kbd> | open Alacritty / Chrome / Zed / Notes / Music |
| <kbd>⌘ʳY</kbd> | theme picker |

## Workspaces

| Keys | Action |
|---|---|
| <kbd>⌥1</kbd> … <kbd>⌥9</kbd> | go to workspace 1–9 |
| <kbd>⌥B</kbd> <kbd>⌥E</kbd> <kbd>⌥M</kbd> <kbd>⌥N</kbd> <kbd>⌥P</kbd> <kbd>⌥T</kbd> <kbd>⌥V</kbd> | go to Browser · mEdia · Messages · Notes · Programming · Terminal · Visual |
| <kbd>⌥⇧</kbd> + any of the above | move the focused window to that workspace |
| <kbd>⌘Tab</kbd> / <kbd>⌘⇧Tab</kbd> | next / previous workspace with windows (replaces the macOS app switcher) |
| <kbd>⌥Tab</kbd> | back to the previous workspace |
| <kbd>⌥⇧Tab</kbd> | move this workspace to the other display |
| 4-finger swipe ← → | previous / next workspace (empty ones are skipped) |

Empty workspaces can't be switched to, as in Omarchy: <kbd>⌥E</kbd> does nothing until a media app is open.

## Windows

| Keys | Action |
|---|---|
| <kbd>⌥H</kbd> <kbd>⌥J</kbd> <kbd>⌥K</kbd> <kbd>⌥L</kbd> | focus left / down / up / right |
| <kbd>⌥⇧H</kbd> <kbd>⌥⇧J</kbd> <kbd>⌥⇧K</kbd> <kbd>⌥⇧L</kbd> | move the window left / down / up / right |
| <kbd>⌥⇧F</kbd> or <kbd>⌃⌘F</kbd> | fullscreen (stays in its workspace; the bar hides) |
| <kbd>⌥⇧Space</kbd> | float / tile the window |
| <kbd>⌥⇧Q</kbd> | close the window |
| <kbd>⌥/</kbd> | switch split direction |
| <kbd>⌥,</kbd> | stack / unstack |
| <kbd>⌥Z</kbd> | turn tiling on / off for this macOS Space |
| <kbd>fn</kbd> + drag | move a window with the mouse (drop on another to swap) |

### Resize mode: <kbd>⌥⇧R</kbd>
<kbd>H</kbd>/<kbd>L</kbd> narrower/wider · <kbd>J</kbd>/<kbd>K</kbd> taller/shorter ·
<kbd>-</kbd>/<kbd>=</kbd> smaller/bigger · <kbd>B</kbd> balance · <kbd>Esc</kbd> or <kbd>↩</kbd> done

### Service mode: <kbd>⌥⇧;</kbd>
<kbd>R</kbd> balance · <kbd>F</kbd> float · <kbd>⌥⇧H/J/K/L</kbd> join with the neighbour ·
<kbd>Esc</kbd> reload config and leave

### Other
<kbd>⌥⇧C</kbd> reload Rift's config.

## Keyboard

| Keys | Action |
|---|---|
| <kbd>fn F1</kbd> / <kbd>fn F2</kbd> | keyboard backlight down / up |

## Top bar (mouse)

| Where | Click | Other |
|---|---|---|
| Workspace number | go there (on the active one: cycle its layout) | scroll: previous / next |
| Clock | calendar | right-click: change the clock format |
| Volume | audio panel | right-click: mute · scroll: ±5% |
| Display | display panel | scroll: brightness |
| Now Playing ♪ | media panel | middle-click: play/pause · scroll: previous/next track |
| Agents 🤖 | usage panel | middle-click: refresh |
| <kbd>‹</kbd> tray | pin the drawer open | hover: show hidden icons |
| Battery | power panel | right-click: show/hide the percentage |
| Bluetooth | Bluetooth panel | right-click: Bluetooth on/off |
| Omarchy logo | OmaCast | right-click: new terminal |

## OmaCast

See [omacast.md](omacast.md#keys). Notes window: <kbd>⌘N</kbd> new · <kbd>⌘P</kbd> search ·
<kbd>⌘⌫</kbd> delete · <kbd>⌘[</kbd> / <kbd>⌘]</kbd> previous/next · <kbd>Esc</kbd> hide.
