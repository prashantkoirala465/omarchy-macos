#!/bin/zsh
# Click a workspace to switch; click the active one to cycle its layout.
# Scroll over workspaces to step through them.
if [[ $1 == click ]]; then
  i=$2
  active=$(rift-cli query workspaces | jq -r '.[] | select(.is_active) | "\(.index) \(.layout_mode)"')
  if [[ ${active%% *} == $i ]]; then
    case ${active#* } in
      traditional|bsp|stack|master_stack) next=scrolling ;;
      scrolling) next=floating ;;
      *) next=traditional ;;
    esac
    rift-cli execute workspace set-layout $next >/dev/null
    sketchybar --trigger rift_update
  else
    rift-cli execute workspace switch $i >/dev/null
  fi
elif [[ $SENDER == mouse.scrolled ]]; then
  (( SCROLL_DELTA > 0 )) && rift-cli execute workspace prev >/dev/null || rift-cli execute workspace next >/dev/null
fi
