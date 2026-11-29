# AI agent skills

Omarchy ships skills that teach coding agents (Claude Code, Codex, Gemini, pi) how Omarchy works:
how to make a theme, a bar plugin, an app or a game, how to customize the desktop, and how to file a
bug. omarchy-macos installs them too, plus one of its own.

```sh
omarchy-macos skills     # install or refresh (also part of install and update)
```

| Skill | From | What it's for |
|---|---|---|
| `omarchy` | Omarchy | customizing the desktop |
| `omarchy-make-theme` | Omarchy | designing a theme: palette rules, contrast, choosing wallpapers |
| `omarchy-make-plugin` | Omarchy | bar widgets and panels |
| `omarchy-make-app` | Omarchy | apps in Omarchy's style |
| `omarchy-make-game` | Omarchy | three.js browser games |
| `omarchy-diagnose-crash` | Omarchy | working out why something crashed |
| `omarchy-contribute` | Omarchy | reporting bugs and sending fixes upstream |
| `omarchy-macos` | this repo | **maps all of the above to macOS** |

Omarchy's skills are written for Linux and Hyprland: they name `~/.config/omarchy/themes`,
`omarchy theme set`, QML plugins and so on. The `omarchy-macos` skill tells the agent what each of
those is here: `~/.config/themes`, `theme set` and `theme check`, SketchyBar items, BarPanel's SwiftUI
panels, OmaCast commands, Rift. So asking "make me a theme inspired by a rainy Tokyo night" follows
Omarchy's design rules and ends up as a working theme on your Mac.

## Where things go

- Omarchy's skills come from a sparse checkout of [basecamp/omarchy](https://github.com/basecamp/omarchy)
  (`quattro`) at `~/.local/share/omarchy`. It holds only the skills, the theme templates and the stock
  themes, for reference; nothing in it runs.
- Each skill is **symlinked** into `~/.claude/skills` and `~/.agents/skills`, and into
  `~/.codex/skills`, `~/.gemini/config/skills` and `~/.pi/agent/skills` when those agents are installed.
  Updating refreshes them in place.
- A skill folder of your own with the same name is never replaced.
- `omarchy-macos install --no-skills` skips this; `omarchy-macos uninstall` removes the links.

## `theme check`

Omarchy's theme skill verifies a theme with `omarchy agent look theme`. The macOS equivalent is:

```sh
theme check <name>          # or a path to a theme folder
```

It checks that `colors.toml` has every Omarchy key, that the colors are `#rrggbb`, the contrast
(foreground on background 7:1, accent and colors 3:1) and the wallpaper sizes (at least 1920×1080).
Then `theme set <name>` and look at the result.
