#!/bin/zsh
# Installs the agent skills that come with Omarchy (basecamp/omarchy default/agents/skills, MIT), plus
# this repo's omarchy-macos skill that maps them to macOS, into every agent's skills folder: what
# Omarchy's `omarchy-agent-skills-link` does on Linux.
#
# Upstream is a sparse checkout at ~/.local/share/omarchy (skills, theme templates and stock themes,
# read as reference; nothing in it is run). Skills are symlinks, so `omarchy-macos skills` (or update)
# refreshes them in place.
setopt extended_glob null_glob
set -e
OM_REPO="${OM_REPO:-$HOME/.local/share/omarchy-macos}"
up="$HOME/.local/share/omarchy"
branch=quattro

if [[ -d $up/.git ]]; then
  git -C "$up" remote get-url origin 2>/dev/null | grep -q 'basecamp/omarchy' \
    || { print -u2 "    ! $up isn't an Omarchy checkout; leaving it alone"; exit 1; }
  git -C "$up" pull --quiet --ff-only 2>/dev/null || true
elif [[ -e $up ]]; then
  print -u2 "    ! $up exists and isn't a git checkout; leaving it alone"; exit 1
else
  mkdir -p "${up:h}"
  git clone --quiet --depth 1 --filter=blob:none --sparse -b $branch https://github.com/basecamp/omarchy.git "$up"
fi
git -C "$up" sparse-checkout set default/agents/skills default/themed themes LICENSE >/dev/null 2>&1 \
  || git -C "$up" sparse-checkout set default/agents/skills default/themed themes >/dev/null

sources=("$up"/default/agents/skills/*(/) "$OM_REPO"/agents/skills/*(/))

# Claude Code and the shared ~/.agents folder always; other harnesses only if they're installed.
dirs=("$HOME/.claude/skills" "$HOME/.agents/skills")
[[ -d $HOME/.codex ]] && dirs+=("$HOME/.codex/skills")
[[ -d $HOME/.gemini ]] && dirs+=("$HOME/.gemini/config/skills")
[[ -d $HOME/.pi ]] && dirs+=("$HOME/.pi/agent/skills")

ours() { [[ -L $1 && ( $(readlink "$1") == "$up"/* || $(readlink "$1") == "$OM_REPO"/* ) ]]; }

n=0
for dir in $dirs; do
  mkdir -p "$dir"
  # drop links of ours whose skill no longer exists
  for link in "$dir"/*(@); do
    ours "$link" && [[ ! -d $(readlink "$link") ]] && rm "$link"
  done
  for src in $sources; do
    link="$dir/${src:t}"
    # a folder or link of the user's own with the same name wins
    [[ -e $link || -L $link ]] && ! ours "$link" && continue
    ln -sfn "$src" "$link"
  done
  n=$((n + 1))
done
print -r -- "    ✓ ${#sources} agent skills (Omarchy's + omarchy-macos) linked into $n skill folders"
