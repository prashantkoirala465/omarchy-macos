#!/bin/zsh
# Omarchy's speaker glyphs (headphones when a headphone output is active); scroll = ±5%.
BP="$HOME/.local/bin/barpanel"
if [[ $SENDER == mouse.scrolled ]]; then
  (( SCROLL_DELTA > 0 )) && "$BP" volume 5 || "$BP" volume -5
  sleep 0.05
fi
sketchybar --set volume icon="$("$BP" volume-icon)"
