# Troubleshooting

Start with:
```sh
omarchy-macos doctor
```

## Windows don't tile / keybinds do nothing
Rift needs **Accessibility**: System Settings → Privacy & Security → Accessibility → enable `rift`.
Then run `rift service restart`. If it's listed but still does nothing, remove it with **−**, re-add
it, and restart.

## The top bar is missing
- `brew services restart sketchybar`
- Check the log: `tail /tmp/sketchybar_$USER.err.log` (or run `sketchybar` in a terminal to see errors)
- In fullscreen the bar hides on purpose. Press <kbd>⌥⇧F</kbd> to leave fullscreen.

## Clicking bar icons doesn't open panels
BarPanel isn't running: `launchctl kickstart -k gui/$(id -u)/local.barpanel`.
Its log is `/tmp/barpanel_$USER.err.log`.

## ⌘Space opens Spotlight, not OmaCast
Spotlight still owns the shortcut. Turn it off in System Settings → Keyboard → Keyboard Shortcuts →
Spotlight, or re-run `omarchy-macos install`. Then restart OmaCast
(`launchctl kickstart -k gui/$(id -u)/local.omacast`). Another launcher such as Raycast or Alfred
holding ⌘Space causes the same problem.

## Pasting from Clipboard History / emoji does nothing
OmaCast needs **Accessibility** to send ⌘V. The entry is still copied, so press ⌘V yourself.

## Now Playing doesn't show what's playing
Check `media-control get` in a terminal.
- It shows nothing: the app isn't publishing Now Playing info (most browsers and media apps do).
- It works: restart BarPanel. BarPanel looks for `media-control` once at launch.

## Icons show as boxes or question marks
The fonts are missing: `brew install --cask font-jetbrains-mono-nerd-font`, then
`omarchy-macos install` (which also adds the Omarchy logo font), then `omarchy-macos restart`.

## Alacritty "can't be opened"
It isn't notarized. Open System Settings → Privacy & Security and click **Open Anyway** (once).

## A theme change didn't reach an app
`theme set <name>` prints `(failed: …)` for any app it couldn't update. Common causes:
- **Chrome:** run `theme-setup-chrome` once. Chrome only reads the color when it starts, so it gets
  restarted with your tabs.
- **macOS dark mode / wallpaper:** allow Terminal (or whatever runs `theme`) to control
  **System Events** under Privacy & Security → Automation.

## Borders stay visible in Mission Control
You're running an unpatched `borders`. `omarchy-macos update` rebuilds the patched one into
`~/.local/bin/borders`. Make sure no Homebrew `borders` service is also running:
`brew services stop borders`.

## A build failed
The logs are in `~/.local/state/omarchy-macos/build-*.log`. Update the Command Line Tools
(`softwareupdate --list`) and re-run `omarchy-macos install`.

## Still stuck?
Open an issue with the output of `omarchy-macos doctor` and `sw_vers`.

## DNS doesn't change

`omarchy-dns` sets DNS on every Wi-Fi and Ethernet service with `networksetup`. Admin accounts can do
that without a password; standard accounts get a password prompt. Check what's set with
`omarchy-dns servers`, and go back to your router's DNS with `omarchy-dns DHCP`. A VPN or a profile
that manages DNS overrides these settings.

## The Wi-Fi QR code says it can't read the password

The password is in the System keychain. Clicking the share button makes macOS ask you to allow
access; if you click *Deny*, try again and allow it. Enterprise (802.1X) networks can't be shared with
a QR code.
