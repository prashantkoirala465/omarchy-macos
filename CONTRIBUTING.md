# Contributing

Thanks for wanting to help! omarchy-macos has **opinionated defaults** (workspaces, app routing,
shortcuts) modelled on Omarchy. Fixes and improvements that make it better for everyone are very
welcome. For big changes to the defaults, please open an issue first so we can talk it through.

## Good first contributions
- Bug fixes: something doesn't install, render or behave like Omarchy
- Getting closer to Omarchy (compare with [basecamp/omarchy](https://github.com/basecamp/omarchy))
- New themes, or fixes to how a theme maps onto an app
- Documentation: anything that confused you while installing
- Support for more macOS versions or setups (external displays, other keyboards)

## Development setup

```sh
gh repo clone prashantkoirala465/omarchy-macos ~/.local/share/omarchy-macos
cd ~/.local/share/omarchy-macos
./install.sh          # install from your working copy
```

The installer copies files into place, so after editing:

| You changed | Run |
|---|---|
| `src/barpanel` | `zsh src/barpanel/build.sh && launchctl kickstart -k gui/$(id -u)/local.barpanel` |
| `src/omacast` | `zsh src/omacast/build.sh && launchctl kickstart -k gui/$(id -u)/local.omacast` |
| `bin/*`, `share/*`, `themes/*` | `omarchy-macos update` (or copy the file to `~/.local/bin`) |
| `config/*` | `omarchy-macos update --configs` (backs up yours), or edit `~/.config/...` and copy back |
| `install/*`, `bin/omarchy-macos` | re-run `./install.sh`; it's idempotent |

Only the **Command Line Tools** are needed, not Xcode.

## Guidelines

**Match Omarchy.** Sizes, colors and behavior follow Omarchy's shell (`shell/Ui/*.qml`,
`shell/Commons/Style.qml` on the `quattro` branch). When you port something, cite the source file and
line in a comment, as the existing code does.

**Keep the install safe.**
- Every step must be idempotent: running it twice changes nothing the second time.
- Never overwrite a user's file without `backup` (see `install/lib.sh`).
- Everything installs into the home folder. Anything that needs `sudo` must be optional, ask first
  and be documented.
- Don't weaken macOS security. In particular, don't strip quarantine flags or bypass TCC.
- No telemetry. Network calls are limited to installs and the documented runtime APIs (rates, weather).

**Code style**
- Shell: zsh for repo scripts (`#!/bin/zsh`), POSIX `sh` where speed matters (`rift-ws`). Quote your
  variables. `zsh -n` must pass.
- Swift: builds with `swiftc` from the CLT. No SwiftUI macros (`@State`, `@Observable`), because
  the CLT has no macro plugins. Use `ObservableObject` + `@Published`, or BarPanel's `@Local`.
- Python: standard library only. Run with `-I`.
- Two-space indentation (see `.editorconfig`).

**Privacy.** Never commit personal data: names, emails, Wi-Fi names, device names, paths with your
username, tokens. Use `$HOME`, and `__HOME__` in LaunchAgent templates.

## Screenshots

The images in `docs/images/` are made by [tools/screenshots](tools/screenshots), which stages a
demo desktop, turns on BarPanel's demo mode (sample Wi-Fi networks and IP, device names without
their owner's name) and captures every panel, the launcher and each theme. Use it, or
`barpanel demo on`, for screenshots in pull requests, so your own network and device names stay out
of them. Check every image before committing it.

## Pull requests
1. Fork, then branch from `main` (`fix/bar-clipping`, `feat/new-panel`).
2. Keep each PR to one change. Describe what and why, with a screenshot for anything visual.
3. Make sure CI passes (syntax checks plus building both apps on macOS).
4. Update the docs and `CHANGELOG.md` (under *Unreleased*) if behavior changes.

Commit messages: short imperative subject (`Fix tray drawer collapsing on hover`), with details in
the body if needed.

## Reporting bugs
Use the bug report template. Please include `omarchy-macos doctor`, `sw_vers` and what you expected.

By contributing you agree that your contributions are licensed under the [MIT License](LICENSE), and
you agree to follow the [Code of Conduct](CODE_OF_CONDUCT.md).
