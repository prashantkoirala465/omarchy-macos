#!/bin/zsh
# Omarchy workspaces: plain numbers in the bar's text color; the active one shows its
# layout glyph instead (tiling 󱓻, scrolling 󰝥, floating 󰔶); empty ones at 50%.
# Only workspaces with windows, plus the active one, are shown.
source "${CONFIG_DIR:-$HOME/.config/sketchybar}/colors.sh"
json=$(rift-cli query workspaces 2>/dev/null) || exit 0
args=()
while IFS=$'\t' read -r idx name active count layout; do
  if [[ $active == true || $count -gt 0 ]]; then
    if [[ $active == true ]]; then
      case $layout in
        scrolling) label=$'\U000f0765' ;;
        floating)  label=$'\U000f0536' ;;
        *)         label=$'\U000f14fb' ;;
      esac
    else label=$name; fi
    color=$FG; (( count == 0 )) && [[ $active != true ]] && color=$DIM
    size=13; [[ $active == true ]] && size=18
    args+=(--set space.$idx drawing=on label="$label" label.color=$color label.font="$FONT:Regular:$size.0")
  else
    args+=(--set space.$idx drawing=off)
  fi
done < <(print -r -- "$json" | jq -r '.[] | [.index, .name, .is_active, .window_count, .layout_mode] | @tsv')
sketchybar "${args[@]}"
