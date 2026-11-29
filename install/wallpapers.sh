#!/bin/zsh
# Downloads the official Omarchy theme wallpapers (omacom/omarchy-themes-backgrounds, MIT)
# into ~/.config/themes/<theme>/backgrounds. Kept out of this repo because they're ~70 MB.
set -e
cache="$HOME/.cache/omarchy-macos/backgrounds"
if [[ -d $cache/.git ]]; then
  git -C "$cache" pull --quiet --ff-only 2>/dev/null || true
else
  mkdir -p "${cache:h}"
  git clone --quiet --depth 1 https://github.com/omacom/omarchy-themes-backgrounds.git "$cache"
fi
n=0
for d in "$cache"/*(/); do
  t="${d:t}"
  [[ -d $HOME/.config/themes/$t ]] || continue
  mkdir -p "$HOME/.config/themes/$t/backgrounds"
  rsync -a --exclude '.*' "$d/" "$HOME/.config/themes/$t/backgrounds/"
  n=$((n + 1))
done
cp -f "$cache/LICENSE" "$HOME/.config/themes/LICENSE-omarchy-backgrounds" 2>/dev/null || true
print -r -- "    ✓ wallpapers for $n themes"
