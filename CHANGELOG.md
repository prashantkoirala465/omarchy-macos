# Changelog

All notable changes are listed here. The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and the project uses [Semantic Versioning](https://semver.org/).

## [Unreleased]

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

[Unreleased]: https://github.com/prashantkoirala465/omarchy-macos/compare/v0.2.0...HEAD
[0.2.0]: https://github.com/prashantkoirala465/omarchy-macos/compare/v0.1.0...v0.2.0
[0.1.0]: https://github.com/prashantkoirala465/omarchy-macos/releases/tag/v0.1.0
