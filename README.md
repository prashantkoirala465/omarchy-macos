<div align="center">

# omarchy-macos

**[Omarchy](https://omarchy.org)'s look and keyboard-driven workflow, rebuilt natively for macOS.**

Tiling workspaces · an Omarchy top bar with real panels · a Raycast-style launcher · 26 themes that recolor everything at once

[Install](#install) · [What you get](#what-you-get) · [Keybindings](docs/keybindings.md) · [Themes](docs/themes.md) · [Docs](docs/README.md) · [Contributing](CONTRIBUTING.md)

</div>

---

> [!NOTE]
> **This is my opinionated setup.** It's the Mac I drive every day, published so you can have it too.
> The workspaces, app routing and shortcuts reflect how I work (a terminal on `T`, a browser on `B`,
> an editor on `P`…). Everything is plain config you can change: see [Customizing](docs/customizing.md).

## Install

You need a Mac with **Apple silicon** and **macOS 14 Sonoma or later**. One command does everything:

```sh
git clone https://github.com/prashantkoirala465/omarchy-macos.git ~/.local/share/omarchy-macos
~/.local/share/omarchy-macos/install.sh
```

It installs Homebrew (if needed), the packages, builds the native apps, installs the configs and
themes, starts everything at login, and walks you through the one-time macOS permissions. It takes
about 5–10 minutes, mostly downloads and compiling. Run it again any time: it's safe to re-run, and
it repairs anything that's missing.

<details>
<summary>Options</summary>

```sh
./install.sh --theme catppuccin    # start with another theme (see docs/themes.md)
./install.sh --with-apps           # also install Google Chrome and Zed
./install.sh --no-wallpapers       # skip the ~70 MB of theme wallpapers
./install.sh --yes                 # don't ask questions; take the defaults
```

</details>

**After installing,** grant **Accessibility** to Rift when macOS asks (tiling and keybinds need it).
The [install guide](docs/install.md) covers every prompt.

| Command | Does |
|---|---|
| `omarchy-macos update` | pull the latest version and rebuild (your configs are kept) |
| `omarchy-macos doctor` | check every part is installed and running |
| `omarchy-macos restart` | restart the window manager, bar, panels, borders and launcher |
| `omarchy-macos uninstall` | remove it, restoring the menu bar and Spotlight |

## What you get

| | Omarchy (Linux) | omarchy-macos |
|---|---|---|
| **Tiling** | Hyprland | [Rift](https://github.com/acsandmann/rift): 16 named workspaces, i3-style tiles, 4-finger swipes |
| **Top bar** | Omarchy shell | [SketchyBar](https://github.com/FelixKratz/SketchyBar) + **BarPanel**, a native SwiftUI app that draws Omarchy's panels |
| **Launcher** | Walker / oma-cast | **OmaCast**: a native port of [oma-cast](https://github.com/typecraft-dev/oma-cast) on ⌘Space |
| **Themes** | `omarchy-theme-set` | `theme set <name>`: 26 themes (Omarchy's 24 + 2), applied to everything live |
| **Window borders** | Hyprland borders | [JankyBorders](https://github.com/FelixKratz/JankyBorders), patched for macOS 27, colored per theme |
| **Terminal** | Alacritty + Starship | Alacritty, JetBrains Mono Nerd Font, Omarchy's Starship prompt, themed |

### Workspaces and tiling
- **16 workspaces:** `1`–`9` plus `B` (browser), `E` (media), `M` (messages), `N` (notes),
  `P` (programming), `T` (terminal), `V` (visual). Switch with <kbd>⌥</kbd>+key.
- **Apps open on their workspace** and take you there. When you close a workspace's last window,
  you go back to the workspace you were on before. Empty workspaces are skipped, as in Omarchy.
- **Fullscreen stays inside the workspace** (<kbd>⌥⇧F</kbd> or <kbd>⌃⌘F</kbd>). The bar hides and
  swipes still reach it.

### The top bar
Workspaces on the left, the clock in the middle, and status icons on the right. Every icon opens a
native panel styled like Omarchy's:

- **Calendar** with week numbers
- **Audio:** output and input devices, volume
- **Wi-Fi:** networks, join, live speed, ping, Omarchy's speed-test gauges, a DNS switcher (DHCP · Cloudflare · Google · Custom) and a QR code to share the network
- **Bluetooth:** devices, connect
- **Power:** battery health, time left, stay awake
- **Display:** brightness, resolution, night light
- **Now Playing:** any app's media, Chrome/YouTube included, with art, seek and controls
- **Agents:** Claude Code usage, today and this week
- **Tray drawer:** hover <kbd>‹</kbd> to reveal hidden icons

Click the Omarchy logo to open OmaCast.

### OmaCast (⌘Space)
A Raycast-style launcher built from oma-cast's own engine:

- **Apps and commands:** fuzzy search, ranked by how often you use them
- **Calculator:** math, percentages, units and dates. **Currency:** type `25$` to get your local currency at
  today's rate
- **Clipboard history:** text, links, colors, files and images, with pinning. Copies that password
  managers mark as secret are never recorded
- **Emoji picker** and **color picker** (copies the hex)
- **Notes:** a floating notes window, saved as Markdown while you type
- **Theme switcher** with a live preview

### Themes
`theme set tokyo-night` recolors all of these at once:
- the terminal, bar, panels and launcher
- window borders
- btop
- Neovim (Omarchy's LazyVim setup, switching live) and Zed (a generated theme)
- macOS light/dark mode and the wallpaper
- Chrome's toolbar (optional)

See [docs/themes.md](docs/themes.md).

## Documentation

| | |
|---|---|
| [Install guide](docs/install.md) | requirements, every step and permission, a new-Mac walkthrough |
| [Keybindings](docs/keybindings.md) | all shortcuts |
| [Components](docs/components.md) | how the parts fit together, where everything lives |
| [Themes](docs/themes.md) | using, adding and making themes |
| [OmaCast](docs/omacast.md) | launcher features and keys |
| [Customizing](docs/customizing.md) | workspaces, app routing, bar, tray, currency |
| [AI agent skills](docs/agents.md) | Omarchy's skills for Claude Code and other agents, mapped to macOS |
| [Troubleshooting](docs/troubleshooting.md) | fixes for common problems |
| [Uninstall](docs/uninstall.md) | removing everything cleanly |

## Credits

omarchy-macos rebuilds the work of others for macOS. It isn't affiliated with Omarchy or Basecamp.

- [Omarchy](https://github.com/basecamp/omarchy) by DHH and contributors: design, themes,
  wallpapers and the logo font (MIT)
- [oma-cast](https://github.com/typecraft-dev/oma-cast) by typecraft: the launcher engine (MIT)
- [omarchy-plugin-media](https://github.com/sumdahl/omarchy-plugin-media) by sumdahl: the Now
  Playing design (MIT)
- [Rift](https://github.com/acsandmann/rift), [SketchyBar](https://github.com/FelixKratz/SketchyBar),
  [JankyBorders](https://github.com/FelixKratz/JankyBorders) (GPL-3.0, built from source and
  patched at install time), [media-control](https://github.com/ungive/media-control),
  [Alacritty](https://github.com/alacritty/alacritty)

See [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md).

## License

[MIT](LICENSE) © 2026 Prashant Koirala
