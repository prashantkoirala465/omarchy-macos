#!/bin/zsh
# 12-hour clock. Right-click cycles through formats (like Omarchy's clock).
FORMATS=(
  '%A %-I:%M %p'          # Sunday 8:24 PM
  '%-I:%M %p'             # 8:24 PM
  '%a %-d %b  %-I:%M %p'  # Sun 29 Nov  8:24 PM
  '%a %-I:%M %p'          # Sun 8:24 PM
  '%-d %B W%V %Y'         # 29 November W48 2026
  '%A, %-d %B %Y'         # Sunday, 29 November 2026
)
STATE="$HOME/.cache/barpanel/clock_format"
i=$(cat "$STATE" 2>/dev/null); [[ $i == <-> ]] || i=1
if [[ $1 == cycle ]]; then
  i=$(( i % ${#FORMATS} + 1 ))
  mkdir -p "${STATE:h}"; print $i > "$STATE"
fi
sketchybar --set clock label="$(date "+${FORMATS[$i]}")"
