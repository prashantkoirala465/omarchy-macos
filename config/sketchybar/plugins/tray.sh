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

# Is the pointer over the chevron or the open drawer (the bar strip from the chevron's left edge
# to the last drawer icon's right edge)?
inside() {
  local p x y
  p=$(osascript -l JavaScript -e 'ObjC.import("AppKit"); var p=$.NSEvent.mouseLocation, h=$.NSScreen.screens.objectAtIndex(0).frame.size.height; Math.round(p.x)+" "+Math.round(h-p.y)') || return 1
  x=${p% *}; y=${p#* }
  local r=($(for i in tray $items; do sketchybar --query $i; done |
    jq -rs '[.[] | .bounding_rects | to_entries[0].value | select(.origin[0] > -9000)]
            | "\(map(.origin[0]) | min) \(map(.origin[0] + .size[0]) | max) \(map(.size[1]) | max)"'))
  (( ${#r} == 3 && x >= r[1] && x <= r[2] && y >= 0 && y <= r[3] ))
}

case "$1:$SENDER" in
  init:*)  echo 0 > "$STATE.pinned"; echo 1 > "$STATE.open"; collapse ;;
  click:*) if [[ $(cat "$STATE.pinned" 2>/dev/null) == 1 ]]; then echo 0 > "$STATE.pinned"; collapse
           else echo 1 > "$STATE.pinned"; expand; fi
           sketchybar --set tray icon.color=$([[ $(cat "$STATE.pinned") == 1 ]] && echo $ACCENT || echo $FG) ;;
  *:mouse.entered) date +%s%N > "$STATE.token"; expand ;;
  *:mouse.exited|*:mouse.exited.global)
    # Like Omarchy, the chevron and the drawer are one hover area: opening pushes the chevron left
    # from under the pointer, and moving between icons crosses gaps that belong to no item. So an
    # exit only closes the drawer once the pointer is outside the whole area (checked until it is,
    # or until it comes back and a new event takes over).
    t=$(date +%s%N); echo $t > "$STATE.token"
    (sleep 0.25
     while [[ $(cat "$STATE.token") == $t ]]; do
       inside || { collapse; break; }
       sleep 0.25
     done) &! ;;
esac
