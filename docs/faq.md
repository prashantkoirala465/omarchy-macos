# FAQ

### Do I have to turn off System Integrity Protection (SIP)?
No. Nothing in omarchy-macos needs SIP turned off or any other security setting lowered. Rift moves
windows through the Accessibility API, the bar and panels are ordinary apps, and everything installs
into your home folder. The one optional exception is the Chrome toolbar theming, which installs a
single root helper and a sudoers rule for exactly that command (see [install.md](install.md)).

### Why don't windows animate like they do in Hyprland?
On Linux, Hyprland is also the compositor: it knows about a window before its first frame and can
place it, fade it and scale it in. On macOS the system draws every window itself, and a window
manager like Rift only hears about a new window after it's already on screen, wherever the app put
it. Rift can then move it instantly or step it there frame by frame, and the step-by-step version
looks laggy because every frame waits for the app to redraw.

Hyprland-style motion on macOS needs code injected into the system's window server, which requires
SIP to be turned off. So windows snap into place instantly, which is also the snappiest option.
Terminals opened with <kbd>⌘↩</kbd> are the exception: Alacritty accepts a starting position, so
`term-new` opens them directly in the tile Rift is about to give them.

### Which Macs and macOS versions are supported?
Apple silicon Macs with **macOS 14 Sonoma or later**. It's developed and used daily on the current
macOS release. Intel Macs aren't supported: the installer and the built apps assume Apple silicon and
Homebrew in `/opt/homebrew`.

### What does it change about macOS itself?
The installer asks before each of these:
- <kbd>⌘Space</kbd> opens OmaCast instead of Spotlight.
- The menu bar and Dock auto-hide, since the top bar replaces the menu bar. The Dock's old layout
  is saved first.
- Chrome's toolbar follows the theme (only if Chrome is installed; needs your password once).

While Rift runs, <kbd>⌘Tab</kbd> cycles workspaces instead of apps. `omarchy-macos uninstall` puts
all of it back. Your existing config files are backed up before anything replaces them.

### Which permissions does it need?
Only **Accessibility for Rift** is required (tiling and keybindings). OmaCast's Accessibility (for
pasting) is recommended, and Location (Wi-Fi network names) is optional. See the full table in
[install.md](install.md#permissions).

### Does it collect any data?
No telemetry. The only network calls are the install itself (Homebrew, GitHub), currency rates for
the launcher's converter, and the speed test when you run one. The agents panel reads Claude Code's
usage from local files and never sends it anywhere. Clipboard history is stored locally, and copies
that password managers mark as secret are never recorded.

### Can I use a different terminal, editor or browser?
Yes, but the defaults assume Alacritty, Neovim/Zed and Chrome: app routing sends them to their
workspaces, and themes are generated for them. Change the app rules and keybindings in
`~/.config/rift/config.toml` (see [customizing.md](customizing.md)).

### Does it work with an external display?
Rift manages each display separately, and <kbd>⌥⇧Tab</kbd> moves the current workspace to the
other display. SketchyBar draws the bar on every display.

### How do I update or remove it?
`omarchy-macos update` pulls the latest version and rebuilds, keeping your configs.
`omarchy-macos uninstall` removes everything and restores the macOS defaults listed above. See
[uninstall.md](uninstall.md).

### Is this affiliated with Omarchy?
No. It's an independent port of Omarchy's design to macOS, with credit to the original projects in
the [README](../README.md#credits) and [THIRD_PARTY_NOTICES.md](../THIRD_PARTY_NOTICES.md).
