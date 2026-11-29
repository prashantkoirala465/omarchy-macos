#!/bin/zsh
# Night light indicator, Omarchy-style: always hidden until you hover its spot.
# Hover shows it bright when Night Shift is on, faint (45%) when off. Click toggles.
source "${CONFIG_DIR:-$HOME/.config/sketchybar}/colors.sh"
on=$(grep -c '^night=1' ~/.cache/barpanel/state 2>/dev/null)
case $SENDER in
  mouse.entered) (( on )) && c=$FG || c="0x73${FG:4}" ;;
  mouse.exited)  c=0x00000000 ;;
  *) exit 0 ;;
esac
sketchybar --set $NAME icon.color=$c label.drawing=off
