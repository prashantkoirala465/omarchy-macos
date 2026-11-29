# Uninstall

```sh
omarchy-macos uninstall
```

This:

- stops and removes the BarPanel, OmaCast and borders services, the Rift service, and SketchyBar
- deletes `~/Applications/BarPanel.app`, `~/Applications/OmaCast.app` and the commands in `~/.local/bin`
- shows the macOS menu bar again and gives ⌘Space back to Spotlight

It **keeps**:

- your configs (`~/.config/rift`, `sketchybar`, `alacritty`, `themes`)
- your backups (`~/.local/state/omarchy-macos/backups`)
- your OmaCast data (notes, clipboard history: `~/.local/share/omacast`)
- the Homebrew packages

To remove those too:
```sh
brew uninstall rift sketchybar media-control
rm -rf ~/.config/{rift,sketchybar,borders,themes} ~/.local/share/omacast ~/.local/state/{theme,omarchy-macos}
rm -rf ~/.local/share/omarchy-macos ~/.local/src/JankyBorders
```

To remove Chrome theming:
```sh
sudo rm /usr/local/libexec/theme-chrome-policy /etc/sudoers.d/theme-chrome
sudo rm "/Library/Managed Preferences/$USER/com.google.Chrome.plist"
```

To restore a config from before the install, look in `~/.local/state/omarchy-macos/backups/<date>/`.
The folder mirrors your home folder.
