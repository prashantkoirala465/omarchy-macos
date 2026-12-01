<div align="center">

# omarchy-macos

**[Omarchy](https://omarchy.org)'s look and keyboard-driven workflow, rebuilt natively for macOS.**

Tiling workspaces · an Omarchy top bar with real panels · a Raycast-style launcher · 26 themes that recolor everything at once

[![CI](https://github.com/prashantkoirala465/omarchy-macos/actions/workflows/ci.yml/badge.svg)](https://github.com/prashantkoirala465/omarchy-macos/actions/workflows/ci.yml)
[![Release](https://img.shields.io/github/v/release/prashantkoirala465/omarchy-macos?sort=semver)](https://github.com/prashantkoirala465/omarchy-macos/releases)
![macOS 14+](https://img.shields.io/badge/macOS-14%2B-black?logo=apple)
![Apple silicon](https://img.shields.io/badge/Apple%20silicon-arm64-black)
[![License: MIT](https://img.shields.io/badge/license-MIT-blue)](LICENSE)

[Install](#install) · [Screenshots](#screenshots) · [What you get](#what-you-get) · [Keybindings](docs/keybindings.md) · [Themes](docs/themes.md) · [FAQ](docs/faq.md) · [Docs](docs/README.md)

<br>

<img src="docs/images/desktop.jpg" alt="The omarchy-macos desktop: a terminal with fastfetch, Neovim and btop tiled under the Omarchy top bar, in the Coolnight theme" width="100%">

</div>

## Why

Omarchy is a beautiful, keyboard-first Linux desktop. omarchy-macos brings the same experience to the
Mac without fighting macOS: tiling windows on named workspaces, Omarchy's top bar and panels, its
launcher, prompt, shell and editor setup, and its themes, all switching together. The bar, panels
and launcher are native SwiftUI apps, not web views, and nothing needs System Integrity Protection
turned off.

> [!NOTE]
> The defaults are **opinionated**: a terminal on `T`, a browser on `B`, an editor on `P`, and so
> on. Everything is plain config you can change: see [Customizing](docs/customizing.md).

## Install

You need a Mac with **Apple silicon** and **macOS 14 Sonoma or later**. One command does everything:

```sh
git clone https://github.com/prashantkoirala465/omarchy-macos.git ~/.local/share/omarchy-macos
~/.local/share/omarchy-macos/install.sh
```

It installs Homebrew (if needed) and the packages, builds the native apps, installs the configs and
themes, starts everything at login, and walks you through the one-time macOS permissions. It takes
about 5–10 minutes, mostly downloads and compiling. It's safe to run again any time: it repairs
anything that's missing and backs up any file it would replace.

<details>
<summary>Options</summary>

```sh
./install.sh --theme catppuccin    # start with another theme (see docs/themes.md)
./install.sh --with-apps           # also install Google Chrome and Zed
./install.sh --no-wallpapers       # skip the ~70 MB of theme wallpapers
./install.sh --yes                 # don't ask questions; take the defaults
```

</details>

**After installing,** grant **Accessibility** to Rift when macOS asks (tiling and keybindings need
it). The [install guide](docs/install.md) covers every prompt.

| Command | Does |
|---|---|
| `omarchy-macos update` | pull the latest version and rebuild (your configs are kept) |
| `omarchy-macos doctor` | check every part is installed and running |
| `omarchy-macos restart` | restart the window manager, bar, panels, borders and launcher |
| `omarchy-macos uninstall` | remove it, restoring the menu bar and Spotlight |

## Screenshots

### The top bar and its panels

Every icon in the bar opens a native panel drawn with Omarchy's own sizes and colors.

<table>
  <tr>
    <td width="50%"><img src="docs/images/panels/network.png" alt="Wi-Fi panel"><br><sub><b>Wi-Fi</b>: networks, join with a password, forget, live speed and ping, DNS switcher, share as a QR code</sub></td>
    <td width="50%"><img src="docs/images/panels/clock.png" alt="Calendar panel"><br><sub><b>Calendar</b> with week numbers; arrow keys and scroll step through months</sub></td>
  </tr>
  <tr>
    <td><img src="docs/images/panels/audio.png" alt="Audio panel"><br><sub><b>Audio</b>: output and input devices and volume</sub></td>
    <td><img src="docs/images/panels/power.png" alt="Power panel"><br><sub><b>Power</b>: battery health, time left, power profile</sub></td>
  </tr>
  <tr>
    <td><img src="docs/images/panels/bluetooth.png" alt="Bluetooth panel"><br><sub><b>Bluetooth</b>: paired devices, connect in one click</sub></td>
    <td><img src="docs/images/panels/display.png" alt="Display panel"><br><sub><b>Display</b>: brightness, resolution, night light</sub></td>
  </tr>
  <tr>
    <td><img src="docs/images/panels/agents.png" alt="Agents panel"><br><sub><b>Agents</b>: Claude Code usage today and this week</sub></td>
    <td><img src="docs/images/panels/themes.png" alt="Theme picker"><br><sub><b>Theme picker</b>: every theme, previewed</sub></td>
  </tr>
</table>

### OmaCast, the launcher (<kbd>⌘Space</kbd>)

<table>
  <tr>
    <td width="50%"><img src="docs/images/launcher/root.png" alt="OmaCast"><br><sub>Apps and commands, ranked by how often you use them</sub></td>
    <td width="50%"><img src="docs/images/launcher/calc.png" alt="OmaCast calculator"><br><sub>Calculator: math, percentages, units, dates and currencies</sub></td>
  </tr>
  <tr>
    <td><img src="docs/images/launcher/emoji.png" alt="OmaCast emoji picker"><br><sub>Emoji picker</sub></td>
    <td><img src="docs/images/launcher/themes.png" alt="OmaCast theme switcher"><br><sub>Theme switcher with a live preview</sub></td>
  </tr>
</table>

### Themes

`theme set <name>` recolors the terminal, bar, panels, launcher, borders, btop, Neovim, Zed, the
wallpaper and macOS's light/dark mode at once. A few of the 26:

<table>
  <tr>
    <td><img src="docs/images/themes/tokyo-night.jpg" alt="Tokyo Night"><br><sub>Tokyo Night</sub></td>
    <td><img src="docs/images/themes/catppuccin-latte.jpg" alt="Catppuccin Latte"><br><sub>Catppuccin Latte</sub></td>
    <td><img src="docs/images/themes/gruvbox.jpg" alt="Gruvbox"><br><sub>Gruvbox</sub></td>
  </tr>
  <tr>
    <td><img src="docs/images/themes/rose-pine.jpg" alt="Rosé Pine"><br><sub>Rosé Pine</sub></td>
    <td><img src="docs/images/themes/everforest.jpg" alt="Everforest"><br><sub>Everforest</sub></td>
    <td><img src="docs/images/themes/ristretto.jpg" alt="Ristretto"><br><sub>Ristretto</sub></td>
  </tr>
</table>

**[See all 26 themes →](docs/themes.md#gallery)**

## What you get

| | Omarchy (Linux) | omarchy-macos |
|---|---|---|
| **Tiling** | Hyprland | [Rift](https://github.com/acsandmann/rift): 16 named workspaces, dwindle-style tiles, 4-finger swipes |
| **Top bar** | Omarchy shell | [SketchyBar](https://github.com/FelixKratz/SketchyBar) + **BarPanel**, a native SwiftUI app that draws Omarchy's panels |
| **Launcher** | Walker / oma-cast | **OmaCast**: a native port of [oma-cast](https://github.com/typecraft-dev/oma-cast) on <kbd>⌘Space</kbd> |
| **Themes** | `omarchy-theme-set` | `theme set <name>`: 26 themes (Omarchy's 24 + 2), applied to everything live |
| **Window borders** | Hyprland borders | [JankyBorders](https://github.com/FelixKratz/JankyBorders), patched for current macOS, colored per theme |
| **Terminal** | Alacritty + Starship | Alacritty, JetBrains Mono Nerd Font, Omarchy's Starship prompt, themed |
| **Shell** | Omarchy's bash | Omarchy's shell ported to zsh: history, completion menu, fzf, zoxide, aliases |
| **Editor** | omarchy-nvim | Omarchy's LazyVim setup, switching themes live |

### Workspaces and tiling
- **16 workspaces:** `1`–`9` plus `B` (browser), `E` (media), `M` (messages), `N` (notes),
  `P` (programming), `T` (terminal), `V` (visual). Switch with <kbd>⌥</kbd>+key, cycle with
  <kbd>⌘Tab</kbd>.
- **Apps open on their workspace** and take you there. When a workspace's last window closes, you
  go back to where you were. Empty workspaces are skipped, as in Omarchy.
- **New terminals open straight into their tile** instead of appearing in the middle first.
- **Fullscreen stays inside the workspace** (<kbd>⌥⇧F</kbd>). The bar hides and swipes still work.

### The top bar
Workspaces on the left, the clock in the middle, status icons on the right, and a tray drawer
(hover <kbd>‹</kbd>) for the rest. Click the Omarchy logo to open OmaCast.

### OmaCast
- **Apps and commands:** fuzzy search, ranked by use
- **Calculator:** math, percentages, units and dates. **Currency:** type `25$` for your local currency at today's rate
- **Clipboard history:** text, links, colors, files and images, with pinning. Copies that password
  managers mark as secret are never recorded
- **Emoji** and **color** pickers, a floating **notes** window saved as Markdown, and the **theme switcher**

## Essential keys

| Keys | Action |
|---|---|
| <kbd>⌘Space</kbd> | OmaCast launcher |
| <kbd>⌘↩</kbd> / <kbd>⌘⇧↩</kbd> | new terminal / new browser window |
| <kbd>⌥1</kbd>…<kbd>⌥9</kbd>, <kbd>⌥B</kbd> <kbd>⌥T</kbd> <kbd>⌥P</kbd> … | go to a workspace (<kbd>⌥⇧</kbd> + key moves the window there) |
| <kbd>⌘Tab</kbd> | next workspace with windows |
| <kbd>⌥H</kbd> <kbd>⌥J</kbd> <kbd>⌥K</kbd> <kbd>⌥L</kbd> | move focus (<kbd>⌥⇧</kbd> moves the window) |
| <kbd>⌥⇧F</kbd> · <kbd>⌥⇧Space</kbd> · <kbd>⌥⇧Q</kbd> | fullscreen · float · close |

All of them: [docs/keybindings.md](docs/keybindings.md).

## Documentation

| | |
|---|---|
| [Install guide](docs/install.md) | requirements, every step and permission, a new-Mac walkthrough |
| [Keybindings](docs/keybindings.md) | all shortcuts and bar clicks |
| [Components](docs/components.md) | how the parts fit together, where everything lives |
| [Themes](docs/themes.md) | the gallery, using, adding and making themes |
| [OmaCast](docs/omacast.md) | launcher features and keys |
| [Customizing](docs/customizing.md) | workspaces, app routing, bar, tray, currency |
| [FAQ](docs/faq.md) | SIP, animations, macOS versions, Intel Macs, privacy |
| [AI agent skills](docs/agents.md) | Omarchy's skills for Claude Code and other agents, mapped to macOS |
| [Troubleshooting](docs/troubleshooting.md) | fixes for common problems |
| [Uninstall](docs/uninstall.md) | removing everything cleanly |

## Contributing

Bug reports, fixes, themes and docs are welcome. See [CONTRIBUTING.md](CONTRIBUTING.md) for the
development setup, and [SECURITY.md](SECURITY.md) for reporting vulnerabilities.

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
