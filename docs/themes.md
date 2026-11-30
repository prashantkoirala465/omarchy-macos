# Themes

```sh
theme list              # all themes; * marks the current one
theme set catppuccin    # apply one everywhere
theme next / prev       # cycle themes
theme bg next / prev    # cycle the current theme's wallpapers
theme current
theme check <name>      # palette keys, contrast, wallpaper sizes; draws a look image
theme preview <name>    # draw the preview OmaCast shows (themes without one get it automatically)
```

You can also pick themes from OmaCast (type "theme") or with <kbd>⌘ʳY</kbd>.

## Included themes

All of Omarchy's themes: anduril-bluechip, catppuccin, catppuccin-latte, ethereal, everforest,
flexoki-light, gruvbox, hackerman, jade-horse, kanagawa, last-horizon, lumon, lupine, matte-black,
miasma, nord, retro-82, ristretto, rose-pine, solitude, starship, tokyo-night, vantablack, white.

Two extras of my own:

- **coolnight**
- **noctis**, the deep-teal palette of the Noctis editor theme

Neither ships wallpapers, so `theme` draws the Omarchy logo in the theme's accent color. Add your own to
`~/.config/themes/<name>/backgrounds/`.

## What a theme changes

| App | How |
|---|---|
| Alacritty | `~/.config/alacritty/themes/current.toml` (live reload) |
| Shell prompt | Omarchy's Starship prompt uses the terminal's colors, so it changes with Alacritty |
| Top bar | `~/.config/sketchybar/colors.sh` + reload |
| Panels, OmaCast | `~/.local/state/theme/palette.json`, then both are told to recolor |
| Window borders | `~/.config/borders/bordersrc`, using the theme's Hyprland border colors when it has them |
| Neovim (LazyVim) | `~/.local/state/theme/neovim.lua`, which LazyVim's `lua/plugins/theme.lua` links to: the theme's own `neovim.lua` (its colorscheme plugin), else Omarchy's aether template from `colors.toml`. Open Neovims switch live |
| btop | `~/.config/btop/themes/current.theme`; a running btop reloads it |
| Zed | a generated **Omarchy** theme in `~/.config/zed/themes/omarchy.json`, selected in `settings.json` (live; your original settings are kept in `settings.json.bak-omarchy`) |
| macOS | light/dark appearance and the desktop wallpaper |
| Claude Code | Omarchy's Claude theme, rendered to `~/.claude/themes/omarchy.json` and selected as `custom:omarchy` (live; your old setting is kept in `settings.json.bak-omarchy`) |
| Chrome | toolbar color (after `theme-setup-chrome`). Chrome is never restarted: the color shows the next time you open it. (Omarchy refreshes a running browser with `--refresh-platform-policy`; Chrome on macOS ignores that, so it can't change live) |
| OmaCast preview | a theme without `preview.png` gets one drawn: its wallpaper, the bar, a terminal and an editor in its colors (`theme preview <name>`, `theme previews`) |

Each step is independent: if one app is missing, the others still update.

## Making a theme

A theme is a folder in `~/.config/themes/` with at least a `colors.toml` in
[Omarchy's palette format](https://learn.omacom.io/2/the-omarchy-manual/52/making-your-own-theme):

```toml
accent = "#7aa2f7"
background = "#1a1b26"
foreground = "#a9b1d6"
cursor = "#c0caf5"
selection_background = "#33467c"
selection_foreground = "#c0caf5"
red = "#f7768e"
green = "#9ece6a"
yellow = "#e0af68"
blue = "#7aa2f7"
magenta = "#bb9af7"
cyan = "#7dcfff"
# optional: mode = "light" for light themes
```

These files are optional:

- `backgrounds/`: images for the wallpaper (`theme bg next` cycles them)
- `hyprland.lua`, or `hyprland_active_border` / `hyprland_inactive_border` in `colors.toml` (Omarchy's
  keys, e.g. `"rgba(49d6e9ee) rgba(49e9a6ee) 45deg"`): window border colors. Without them, borders use
  the accent and Omarchy's grey, exactly as Omarchy does
- `btop.theme`: a full btop theme (otherwise generated from the palette)
- `neovim.lua`: a LazyVim colorscheme spec, like Omarchy's (otherwise generated on aether.nvim from the palette)
- `chromium.theme`: `r,g,b` for Chrome's toolbar
- `preview.png`: shown in OmaCast's theme switcher (drawn for you if missing)

Themes you add in `~/.config/themes` are kept when you update. Want to share one?
See [CONTRIBUTING.md](../CONTRIBUTING.md).
