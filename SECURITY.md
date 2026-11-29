# Security policy

## What runs with privileges
omarchy-macos installs into your home folder and runs as you. The only privileged piece is
**optional**: `theme-setup-chrome` installs a small root helper, `/usr/local/libexec/theme-chrome-policy`,
plus a sudoers rule (`/etc/sudoers.d/theme-chrome`) that lets your user run **only that helper**
without a password. The helper writes a single Chrome policy (`BrowserThemeColor`, validated as a
`#rrggbb` color) for the calling user. Read it at [share/theme/chrome-policy-helper](share/theme/chrome-policy-helper).

## Data
- Clipboard history and notes are stored only on your Mac, in `~/.local/share/omacast`. Clipboard
  history skips copies marked concealed or transient, which password managers use for secrets.
- The Agents widget reads local Claude Code transcripts. It sends nothing anywhere and reads no
  credentials.
- Network use at runtime: exchange rates (open.er-api.com) and weather (Open-Meteo, coarse
  location rounded to ~1 km). No telemetry.

## Reporting a vulnerability
Please **don't open a public issue**. Use GitHub's
[private vulnerability reporting](https://docs.github.com/en/code-security/security-advisories/guidance-on-reporting-and-writing-information-about-vulnerabilities/privately-reporting-a-security-vulnerability)
on this repository, or contact the maintainer on [GitHub](https://github.com/prashantkoirala465).
You'll get a reply within a week. Supported version: the latest `main`.
