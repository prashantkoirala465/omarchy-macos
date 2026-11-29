#!/bin/zsh
# Battery icon; right-click toggles a percentage label. Red at 10% or below.
source "${CONFIG_DIR:-$HOME/.config/sketchybar}/colors.sh"
LBL="${TMPDIR:-/tmp}/sketchybar_battery_label"
[[ $1 == label ]] && { [[ -f $LBL ]] && rm -f "$LBL" || touch "$LBL"; }
info=$(pmset -g batt)
pct=$(print -r -- "$info" | grep -Eo '[0-9]+%' | head -1 | tr -d '%')
[[ -z $pct ]] && { sketchybar --set battery drawing=off; exit 0; }
discharge=(f007a f007b f007c f007d f007e f007f f0080 f0081 f0082 f0079)
charge=(f089c f0086 f0087 f0088 f089d f0089 f089e f008a f008b f0085)
i=$(( pct / 10 + 1 )); (( i > 10 )) && i=10
if print -r -- "$info" | grep -q "AC Power"; then
  (( pct >= 100 )) && cp=f0085 || cp=${charge[$i]}
else cp=${discharge[$i]}; fi
color=$FG; (( pct <= 10 )) && color=$RED
if [[ -f $LBL ]]; then lbl=(label="$pct%" label.drawing=on label.padding_left=2); else lbl=(label.drawing=off); fi
sketchybar --set battery drawing=on icon="$(printf "\\U000$cp")" icon.color=$color label.color=$color "${lbl[@]}"
