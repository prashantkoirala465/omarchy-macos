# Changelog

All notable changes are listed here. The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and the project uses [Semantic Versioning](https://semver.org/); see
[Versions and releases](CONTRIBUTING.md#versions-and-releases) for how versions are numbered before 1.0.

## [Unreleased]

### Fixed
- **The bar lines up with the notch.** On a notched MacBook the bar is now as tall as the notch
  (32 px instead of 28), the clock sits right-aligned against its left edge instead of hiding behind
  it, the weather and night-light icons sit on its right, and BarPanel's panels open flush below
  it. Displays without a notch are unchanged.
- **`theme set` takes 0.2 seconds instead of up to 10.** It no longer waits for JankyBorders to
  repaint every window, for macOS to switch light/dark mode (now skipped when it already matches),
  or for the wallpaper, which is set in the background (the newest theme's always lands last).
- The bar's volume icon no longer disappears when you switch themes. BarPanel now sets it directly
  on every volume, mute or output change, instead of a script that could time out during the
  bar's reload.
- Neovim no longer pops up "Config Change Detected" in every open window when the theme changes;
  it still switches live.

### Added
- `tools/screenshots/record.zsh`: a ~30-second video of the demo desktop (themes, the bar's
  panels and the launcher) for social posts.

## [0.2.1] - 2026-12-02

### Added
- **Weather**, Omarchy's widget: an icon right of the clock, hidden until you hover its spot like the
  night light. Its panel has Omarchy's layout (big icon and temperature; feels, wind and humidity;
  the next three days) and a city search. No Location permission: the city you set, else
  geo.omarchy.org's guess. Right-click for a summary, middle-click to refresh.
- **More of macOS set up at install** (asked, default yes): no window open/resize animations, no Dock
  bounce, macOS's edge-drag tiling off, click-wallpaper-to-show-desktop off, desktop icons and
  widgets hidden, the Quick Note hot corner off.
- **Mission Control off** at install (asked): its gestures, its shortcuts (⌃↑, ⌃↓; the F3 key still works) and the
  Launchpad pinch. Uninstall restores your previous gesture settings and the shortcuts.

### Fixed
- Downloading Alacritty no longer depends on GitHub's API, whose anonymous rate limit made the
  install fail on shared networks.
- On a fresh Mac, the first theme couldn't write the window-border colors (missing folder), and
  the wallpaper needed an extra Automation permission: it's now set directly, with no prompt. macOS 15 doesn't accept WebP wallpapers, so a JPEG copy is
  used there.
- The installer's permission list now includes Bluetooth (BarPanel asks at first start).
- **Fresh installs failed** with current Homebrew, which won't install from third-party taps until
  they're trusted: the installer now trusts exactly Rift and SketchyBar first. Found by the new
  install test (`.github/workflows/install-test.yml`), which installs on fresh macOS 15 and 26.
- `omarchy-macos uninstall` now restores the Dock (from the backup taken at install), which the docs
  promised but it didn't do.
- BarPanel's demo mode (used for screenshots) now switches the weather to its sample city at once,
  instead of showing your own city until the next refresh.

### Changed
- **Make it yours**: a README section and a guide to customizing by hand or by asking an AI agent,
  with example prompts; customizing.md now covers the shell, prompt, Neovim and themes too.
- **README**: "Why I made this", the story behind the project.
- **Docs**: a Status section (tested on a MacBook Air M1 with macOS 27; other setups untested),
  full acknowledgements and a complete third-party notices file with every project's license, and
  how this differs from Omarchy's own Try Omarchy and Mac Installer.

## [0.2.0] - 2026-12-01

### Added
- **Screenshots** of the desktop, every panel, the launcher and all 26 themes in the README and a
  themes gallery, with the tooling that makes them (`tools/screenshots`).
- **Demo mode** for screenshots: `barpanel demo on` shows sample Wi-Fi networks and IP, device names
  without their owner's name, and a sample city's weather.
- `omacast query <text>` opens the launcher with a search typed in.
- **FAQ** (`docs/faq.md`): SIP, animations, supported Macs, permissions, privacy.
- **New terminals open in their tile**: ⌘↩ runs `term-new`, which works out the tile Rift is about
  to give the window (the selected window split along its longer side, or the whole workspace) and
  opens Alacritty there at that size, instead of in the centre before Rift moves it. It starts
  Alacritty directly rather than through `open`, so the window shows about 0.1 s sooner.
- **Omarchy's Neovim**: LazyVim with Omarchy's omarchy-nvim files, set up by `omarchy-nvim-setup`
  (also run by the installer). Themes ship Omarchy's `neovim.lua` (14 stock themes) or get one
  generated from Omarchy's aether template, and open Neovims switch live. Replaces the NvChad theme
  mapping; an NvChad config is backed up to `~/.config/nvim.bak-<date>`.
- **btop** follows a theme change live (SIGUSR2, like Omarchy).
- **Omarchy's shell** for zsh (`~/.config/omarchy-macos/shell.zsh`, sourced first from `~/.zshrc`):
  Omarchy's history, case-insensitive completion menu, fzf (⌃R, ⌃T, `ff`, `eff`), zoxide `cd`,
  aliases and functions, bat man pages and command window titles, all in the theme's colors.
  Starship, zoxide and mise inits are cached. Installs fzf, fd, lazygit, fastfetch, mise and the
  zsh plugins. In Alacritty, ⌥C opens fzf's folder search; other ⌥ keys still type special characters.
- **Omarchy's git defaults** in `~/.config/git/config`.
- **⌘Tab cycles workspaces**, like SUPER+Tab in Omarchy: ⌘Tab goes to the next workspace that has
  windows, ⌘⇧Tab to the previous one. It replaces the macOS app switcher.
- **OSD:** Omarchy's on-screen display for the keyboard backlight shortcut (macOS shows no HUD for
  it) and scripts: `barpanel osd <volume|brightness|keyboard|mic> <percent>`. Volume and brightness
  keep macOS's own HUD, which can't be turned off, so they don't get a second one.
- Open audio and display panels follow volume and brightness changes made elsewhere.
- **AI agent skills:** Omarchy's skills (make a theme, plugin, app or game; customize; diagnose a
  crash; contribute) are installed for Claude Code and other agents, with an `omarchy-macos` skill
  that maps them to macOS. `omarchy-macos skills` installs or refreshes them. See docs/agents.md.
- **noctis** theme: Noctis's deep-teal palette.
- `theme check <name>`: checks a theme's palette keys, contrast and wallpaper sizes, and draws it.
- **Theme previews:** themes without `preview.png` get one drawn (wallpaper, bar, terminal, editor and
  palette in the theme's colors), so new themes show in OmaCast's switcher. `theme preview`, `theme previews`.
- **Claude Code follows the theme**, using Omarchy's `claude.json.tpl` (`custom:omarchy`, live).
- noctis has its own window borders: a cyan-to-mint gradient.
- Wi-Fi panel: Omarchy's **DNS provider** row (DHCP, Cloudflare, Google, Custom) and a **share
  button** that shows a QR code for the current network. macOS asks to unlock the keychain to
  read the password, as its own Wi-Fi settings do.
- Wi-Fi panel: Omarchy's **speed test**: download and upload gauges on a dark overlay with live
  readings and *Run again* (measured against Cloudflare's speed endpoints). Replaces the Terminal
  `networkQuality` run.
- `omarchy-dns`: show or set DNS from the terminal, for every Wi-Fi and Ethernet service.

### Fixed
- **Wi-Fi panel**: passwords can be typed (the panel takes keyboard focus while a field is open and
  gives it back on close), joined networks are saved like System Settings saves them, failures say
  why (wrong password, out of range, timed out), known networks can be forgotten, hidden networks
  joined from "Other network…", and networks that need a username open Wi-Fi settings. The list
  rescans every 10 s while the panel is open.

### Changed
- **Terminal** is 97% opaque (was 80%), like Omarchy, so the theme's background color is what
  you see instead of a wallpaper tint.
- **Tray drawer** works like Omarchy's: the ‹ chevron and the open drawer are one hover area, so
  moving the mouse over the icons no longer makes the drawer flicker open and shut. The chevron is
  drawn at the bar's icon size, like Omarchy's.
- **Borders** are drawn over the window's edge: a dark line no longer shows between the border
  and the window, and the corners follow the window's curve cleanly.
- **Dwindle layout**, like Omarchy: Rift's `bsp` mode with `split_by_aspect_ratio`, so a new window
  splits the focused one side by side when it's wide and stacked when it's tall. Alt+/ flips a split.
- No window animations: windows snap into place.
- Window borders hug the rounded corners of terminal windows. Alacritty reports no corner radius,
  so JankyBorders used 9 pt instead of the 16 pt macOS draws, leaving a gap at each corner.
- The Dock never slides out and is emptied and shrunk to a sliver, since Mission Control always
  shows it. The old Dock layout is saved to `~/.local/state/omarchy-macos/dock-backup.plist`.
- Alacritty opens new windows small instead of maximized, so ⌘N no longer covers the screen with an
  empty window before Rift tiles it.
- `theme` no longer restarts Chrome. The new toolbar color shows the next time you open it.
- Zed follows the theme: `theme` generates a Zed theme from the palette (color roles from
  Omarchy's VS Code template) and selects it, instead of only switching light/dark.
- Chosen pills (DNS provider, power profile, display modes) keep their outline over the selected
  fill, as Omarchy's bordered buttons do.
- The Omarchy logo opens OmaCast. The Omarchy menu panel was removed (it was slow).
- The shell prompt is Omarchy's Starship config, which uses the terminal's colors and follows
  every theme.
- No blank line above the first prompt in a new terminal. Commands are still separated by a
  blank line, through `~/.config/omarchy-macos/prompt.zsh`.
- Removed the duplicate "Color Picker" command that opened Digital Color Meter; *Pick Color* remains.

### Security
- The Chrome policy helper now validates its whole argument (a multi-line value could add extra
  policy keys). **If you set up Chrome theming before this fix, run `theme-setup-chrome` again.**
- `theme` passes wallpaper paths to AppleScript as arguments instead of building the script from them.

## [0.1.0] - 2026-11-29

First public version of my setup.

### Added
- **Installer:** `install.sh` / `omarchy-macos install|update|doctor|restart|uninstall`.
  Idempotent, backs up existing configs, installs everything into the home folder.
- **Tiling:** Rift config with 16 Omarchy-style workspaces and app routing. Apps focus their
  workspace on open. The installer leaves a workspace when its last window closes and skips empty
  workspaces. Fullscreen stays in its workspace and hides the bar. 4-finger swipes move between
  workspaces.
- **Top bar:** SketchyBar in Omarchy's proportions, with workspaces, a clock, status icons, a
  hover tray drawer, and the Omarchy menu on the logo.
- **BarPanel:** native panels for the calendar, audio, Wi-Fi, Bluetooth, power, display, weather,
  Now Playing (system-wide through media-control), Agents (Claude Code usage), the Omarchy menu
  and the theme picker. Fn+F1/F2 control the keyboard backlight.
- **OmaCast:** a port of oma-cast on ⌘Space with:
  - apps, commands and frecency ranking
  - calculator, and currency conversion to your local currency at daily rates
  - clipboard history and the emoji picker
  - the theme switcher and a color picker
  - floating Markdown notes
- **Themes:** 25 Omarchy themes. `theme set` recolors the terminal, bar, panels, launcher,
  borders, btop, Neovim, Zed, macOS appearance and wallpaper, and Chrome.
- **Window borders:** JankyBorders built from source with a fix for borders lingering in Mission
  Control on macOS 27, using Omarchy's per-theme colors.

[Unreleased]: https://github.com/prashantkoirala465/omarchy-macos/compare/v0.2.1...HEAD
[0.2.1]: https://github.com/prashantkoirala465/omarchy-macos/compare/v0.2.0...v0.2.1
[0.2.0]: https://github.com/prashantkoirala465/omarchy-macos/compare/v0.1.0...v0.2.0
[0.1.0]: https://github.com/prashantkoirala465/omarchy-macos/releases/tag/v0.1.0
