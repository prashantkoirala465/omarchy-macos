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

## Gallery

Every theme on the same desktop (fastfetch, Neovim and btop), with its own wallpaper.

<table>
  <tr>
    <td width="33%"><img src="images/themes/anduril-bluechip.jpg" alt="Anduril Bluechip"><br><sub><b>Anduril Bluechip</b> · <code>theme set anduril-bluechip</code></sub></td>
    <td width="33%"><img src="images/themes/catppuccin.jpg" alt="Catppuccin"><br><sub><b>Catppuccin</b> · <code>theme set catppuccin</code></sub></td>
    <td width="33%"><img src="images/themes/catppuccin-latte.jpg" alt="Catppuccin Latte"><br><sub><b>Catppuccin Latte</b> · <code>theme set catppuccin-latte</code></sub></td>
  </tr>
  <tr>
    <td width="33%"><img src="images/themes/coolnight.jpg" alt="Coolnight"><br><sub><b>Coolnight</b> · <code>theme set coolnight</code></sub></td>
    <td width="33%"><img src="images/themes/ethereal.jpg" alt="Ethereal"><br><sub><b>Ethereal</b> · <code>theme set ethereal</code></sub></td>
    <td width="33%"><img src="images/themes/everforest.jpg" alt="Everforest"><br><sub><b>Everforest</b> · <code>theme set everforest</code></sub></td>
  </tr>
  <tr>
    <td width="33%"><img src="images/themes/flexoki-light.jpg" alt="Flexoki Light"><br><sub><b>Flexoki Light</b> · <code>theme set flexoki-light</code></sub></td>
    <td width="33%"><img src="images/themes/gruvbox.jpg" alt="Gruvbox"><br><sub><b>Gruvbox</b> · <code>theme set gruvbox</code></sub></td>
    <td width="33%"><img src="images/themes/hackerman.jpg" alt="Hackerman"><br><sub><b>Hackerman</b> · <code>theme set hackerman</code></sub></td>
  </tr>
  <tr>
    <td width="33%"><img src="images/themes/jade-horse.jpg" alt="Jade Horse"><br><sub><b>Jade Horse</b> · <code>theme set jade-horse</code></sub></td>
    <td width="33%"><img src="images/themes/kanagawa.jpg" alt="Kanagawa"><br><sub><b>Kanagawa</b> · <code>theme set kanagawa</code></sub></td>
    <td width="33%"><img src="images/themes/last-horizon.jpg" alt="Last Horizon"><br><sub><b>Last Horizon</b> · <code>theme set last-horizon</code></sub></td>
  </tr>
  <tr>
    <td width="33%"><img src="images/themes/lumon.jpg" alt="Lumon"><br><sub><b>Lumon</b> · <code>theme set lumon</code></sub></td>
    <td width="33%"><img src="images/themes/lupine.jpg" alt="Lupine"><br><sub><b>Lupine</b> · <code>theme set lupine</code></sub></td>
    <td width="33%"><img src="images/themes/matte-black.jpg" alt="Matte Black"><br><sub><b>Matte Black</b> · <code>theme set matte-black</code></sub></td>
  </tr>
  <tr>
    <td width="33%"><img src="images/themes/miasma.jpg" alt="Miasma"><br><sub><b>Miasma</b> · <code>theme set miasma</code></sub></td>
    <td width="33%"><img src="images/themes/noctis.jpg" alt="Noctis"><br><sub><b>Noctis</b> · <code>theme set noctis</code></sub></td>
    <td width="33%"><img src="images/themes/nord.jpg" alt="Nord"><br><sub><b>Nord</b> · <code>theme set nord</code></sub></td>
  </tr>
  <tr>
    <td width="33%"><img src="images/themes/retro-82.jpg" alt="Retro 82"><br><sub><b>Retro 82</b> · <code>theme set retro-82</code></sub></td>
    <td width="33%"><img src="images/themes/ristretto.jpg" alt="Ristretto"><br><sub><b>Ristretto</b> · <code>theme set ristretto</code></sub></td>
    <td width="33%"><img src="images/themes/rose-pine.jpg" alt="Rosé Pine"><br><sub><b>Rosé Pine</b> · <code>theme set rose-pine</code></sub></td>
  </tr>
  <tr>
    <td width="33%"><img src="images/themes/solitude.jpg" alt="Solitude"><br><sub><b>Solitude</b> · <code>theme set solitude</code></sub></td>
    <td width="33%"><img src="images/themes/starship.jpg" alt="Starship"><br><sub><b>Starship</b> · <code>theme set starship</code></sub></td>
    <td width="33%"><img src="images/themes/tokyo-night.jpg" alt="Tokyo Night"><br><sub><b>Tokyo Night</b> · <code>theme set tokyo-night</code></sub></td>
  </tr>
  <tr>
    <td width="33%"><img src="images/themes/vantablack.jpg" alt="Vantablack"><br><sub><b>Vantablack</b> · <code>theme set vantablack</code></sub></td>
    <td width="33%"><img src="images/themes/white.jpg" alt="White"><br><sub><b>White</b> · <code>theme set white</code></sub></td>
  </tr>
</table>

## Included themes

All of Omarchy's themes: anduril-bluechip, catppuccin, catppuccin-latte, ethereal, everforest,
flexoki-light, gruvbox, hackerman, jade-horse, kanagawa, last-horizon, lumon, lupine, matte-black,
miasma, nord, retro-82, ristretto, rose-pine, solitude, starship, tokyo-night, vantablack, white.

Two extras made for this project:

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
