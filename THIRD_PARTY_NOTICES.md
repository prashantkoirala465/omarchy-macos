# Third-party notices

omarchy-macos includes or adapts work from these projects. Thank you to their authors.

| Project | Used for | License | Where |
|---|---|---|---|
| [Omarchy](https://github.com/basecamp/omarchy) © David Heinemeier Hansson | theme palettes (`themes/*/colors.toml`, `hyprland.lua`, `btop.theme`, `chromium.theme`, `preview.png`), panel and bar design, logo font (downloaded at install) | MIT | [themes/LICENSE-omarchy](themes/LICENSE-omarchy) |
| [omarchy-themes-backgrounds](https://github.com/omacom/omarchy-themes-backgrounds) | theme wallpapers (downloaded at install, not stored here) | MIT | [themes/LICENSE-omarchy-backgrounds](themes/LICENSE-omarchy-backgrounds) |
| [Omarchy theme templates](https://github.com/basecamp/omarchy/tree/quattro/default/themed) © David Heinemeier Hansson | `share/theme/templates/claude.json.tpl` (Claude Code theme) | MIT | [themes/LICENSE-omarchy](themes/LICENSE-omarchy) |
| [Omarchy agent skills](https://github.com/basecamp/omarchy/tree/quattro/default/agents/skills) © David Heinemeier Hansson | the `omarchy*` agent skills, theme templates and stock themes, checked out at install into `~/.local/share/omarchy` (not stored here) | MIT | [LICENSE](https://github.com/basecamp/omarchy/blob/quattro/LICENSE) |
| [oma-cast](https://github.com/typecraft-dev/oma-cast) © typecraft and omacast contributors | the launcher engine (`src/omacast/Resources/js`), emoji data; OmaCast's design | MIT | [src/omacast/Resources/LICENSE-omacast](src/omacast/Resources/LICENSE-omacast) |
| [omarchy-plugin-media](https://github.com/sumdahl/omarchy-plugin-media) © sumdahl | design of the Now Playing widget (rebuilt in Swift, no code copied) | MIT | — |
| [JankyBorders](https://github.com/FelixKratz/JankyBorders) © Felix Kratz | window borders, **built from upstream source at install time** with `patches/jankyborders-mission-control.patch` applied; not redistributed in binary form | GPL-3.0 | the patch is GPL-3.0 like the code it modifies |

Installed from their own sources (not included here): [Rift](https://github.com/acsandmann/rift),
[SketchyBar](https://github.com/FelixKratz/SketchyBar) (GPL-3.0),
[media-control](https://github.com/ungive/media-control),
[Alacritty](https://github.com/alacritty/alacritty) (Apache-2.0),
[JetBrains Mono](https://github.com/JetBrains/JetBrainsMono) / [Nerd Fonts](https://github.com/ryanoasis/nerd-fonts) (OFL-1.1),
[Homebrew](https://brew.sh).

Exchange rates come from [open.er-api.com](https://www.exchangerate-api.com/docs/free) and
weather from [Open-Meteo](https://open-meteo.com), both free public APIs used at runtime.

omarchy-macos is an independent project and isn't affiliated with or endorsed by Omarchy,
Basecamp or 37signals.
