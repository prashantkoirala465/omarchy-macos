# Customizing

Everything here is my setup. Change it freely. `omarchy-macos update` never overwrites your configs
unless you pass `--configs`, and even then it backs them up first.

## Workspaces and app routing
`~/.config/rift/config.toml`

- **Send an app to a workspace:** add a line to `app_rules`. Find an app's id with
  `osascript -e 'id of app "Figma"'`.
  ```toml
  { app_id = "com.figma.Desktop", workspace = "V", focus = true },
  ```
  `focus = true` switches to the workspace when the app opens. Use `floating = true` for apps that
  shouldn't tile.
- **Which display a workspace lives on:** `workspace_rules`. `"builtin"` is the laptop screen;
  `"right"` / `"left"` is an external display. If your monitor sits on the left, swap `right` for
  `left`.
- **Gaps:** `[settings.layout.gaps]`. The outer top gap is 38 (28 for the bar + 10).
- **Shortcuts:** `[keys]`. Rift reloads the file on save.

Rift's options are documented at [acsandmann.github.io/rift-docs](https://acsandmann.github.io/rift-docs/).

## Opening apps with right ⌘
`"MetaRight + <key>"` bindings in the same file. Uncomment or add your own:
```toml
"MetaRight + F" = { exec = ["/usr/bin/open", "-a", "Figma"] }
```

## The bar
`~/.config/sketchybar/sketchybarrc`

- **Reorder or remove right-side items.** They're added right to left: battery, Wi-Fi, volume,
  media, agents, then the tray drawer.
- **Tray drawer:** list the items to hide in `~/.config/sketchybar/tray.conf`, one per line. To
  hide a new item, also give it the tray hover handling: `script="$PLUGIN_DIR/tray.sh"` and
  `--subscribe <item> mouse.entered mouse.exited`.
- **Other apps' icons in the tray:** SketchyBar can mirror macOS menu-bar extras with
  `sketchybar --add alias "<App>" right`. This needs Screen Recording permission. On macOS 27 the
  system draws every extra inside a single window, so there's nothing to mirror; it works on earlier
  versions.
- After editing, run `sketchybar --reload`.

## Window borders
The width and style are in `borders()` in `~/.local/bin/theme` (`width=4.0`, `style=round`), because
`theme` regenerates `bordersrc` on every theme change.

## Terminal
`~/.config/alacritty/alacritty.toml`. Don't edit `themes/current.toml`; `theme` writes it.

## Panels and launcher
Both are SwiftUI apps in this repo. Edit the source, then rebuild:
```sh
zsh ~/.local/share/omarchy-macos/src/barpanel/build.sh && launchctl kickstart -k gui/$(id -u)/local.barpanel
zsh ~/.local/share/omarchy-macos/src/omacast/build.sh  && launchctl kickstart -k gui/$(id -u)/local.omacast
```
Only the Command Line Tools are needed, not Xcode. Note that the SwiftUI macros (`@State`,
`@Observable`) aren't available with the CLT alone. Use `@Published` on an `ObservableObject`, or
the `@Local` wrapper in BarPanel's `UI.swift`.

## Agents widget
It reads local Claude Code transcripts (`~/.claude/projects`). `CLAUDE_CONFIG_DIR` is honored.
Middle-click the icon to refresh it.
