#!/bin/zsh
# Omarchy tray drawer: a chevron at the start of the right section. Hovering the chevron
# slides the drawer items out (width reveal, 200ms in / 135ms out, like Omarchy's Tray.qml);
# leaving the chevron + drawer slides them back. Click the chevron to keep it open.
# Drawer members: ~/.config/sketchybar/tray.conf (one bar item name per line).
source "$HOME/.config/sketchybar/colors.sh"
CONF="$CONFIG_DIR/tray.conf"; [[ -z $CONFIG_DIR ]] && CONF="$HOME/.config/sketchybar/tray.conf"
STATE="$HOME/.local/state/sketchybar-tray"
SLOT=29
items=(${(f)"$(grep -v '^\s*#' "$CONF" 2>/dev/null | grep -v '^\s*$')"})

expand() {
  [[ $(cat "$STATE.open" 2>/dev/null) == 1 ]] && return
  echo 1 > "$STATE.open"
  args=()
  for i in $items; do args+=(--set "$i" drawing=on icon.width=0); done
  sketchybar "${args[@]}"
  args=(--animate tanh 12)
  for i in $items; do args+=(--set "$i" icon.width=$SLOT); done
  sketchybar "${args[@]}"
}
collapse() {
  [[ $(cat "$STATE.pinned" 2>/dev/null) == 1 ]] && return
  echo 0 > "$STATE.open"
  args=(--animate tanh 8)
  for i in $items; do args+=(--set "$i" icon.width=0); done
  sketchybar "${args[@]}"
  sleep 0.14
  [[ $(cat "$STATE.open") == 0 ]] || return
  args=()
  for i in $items; do args+=(--set "$i" drawing=off); done
  sketchybar "${args[@]}"
}

case "$1:$SENDER" in
  init:*)  echo 0 > "$STATE.pinned"; echo 1 > "$STATE.open"; collapse ;;
  click:*) if [[ $(cat "$STATE.pinned" 2>/dev/null) == 1 ]]; then echo 0 > "$STATE.pinned"; collapse
           else echo 1 > "$STATE.pinned"; expand; fi
           sketchybar --set tray icon.color=$([[ $(cat "$STATE.pinned") == 1 ]] && echo $ACCENT || echo $FG) ;;
  *:mouse.entered) date +%s%N > "$STATE.token"; expand ;;
  *:mouse.exited|*:mouse.exited.global)
    t=$(date +%s%N); echo $t > "$STATE.token"
    # a short grace so moving from the chevron onto a drawer icon doesn't flicker it shut
    (sleep 0.3; [[ $(cat "$STATE.token") == $t ]] && collapse) &! ;;
esac
