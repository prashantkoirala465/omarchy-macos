#!/bin/zsh
# capture.zsh [out-dir] — stages a demo desktop on workspace 3 and captures the screenshots in
# docs/images: the desktop, every bar panel, the launcher and each theme. export.zsh crops and
# compresses them into docs/images.
#
# Needs Screen Recording for the terminal you run it from, and about five minutes with your hands
# off the Mac (it switches workspaces and themes). Your theme and workspace are restored at the end,
# even if it's interrupted. BarPanel's demo mode keeps your Wi-Fi and device names out of the shots,
# but look at every image before committing it.
setopt no_nomatch
CAP=${0:A:h}
OUT=${1:-$CAP/raw}; mkdir -p $OUT; : > $OUT/log.txt
A=/Applications/Alacritty.app/Contents/MacOS/alacritty
REPO=${CAP:h:h}
WS=2   # workspace "3"
log() { print -r -- "[$(date +%T)] $*" | tee -a $OUT/log.txt; }
shot() { sleep ${2:-0.8}; screencapture -x -t png "$OUT/$1.png"; log "shot $1"; }
wid() { rift-cli query windows | python3 -c "import json,sys;print(next((str(w['id']['idx']) for w in json.load(sys.stdin) if w['title']=='$1'),''))"; }

start_theme=$(theme current)
start_ws=$(rift-cli query workspaces | python3 -c "import json,sys;print([w['index'] for w in json.load(sys.stdin) if w['is_active']][0])")
log "start theme=$start_theme ws=$start_ws"

restore() {
  log "restoring"
  barpanel close 2>/dev/null; omacast hide 2>/dev/null
  pkill -f 'alacritty -T omx-demo' 2>/dev/null
  barpanel demo off >/dev/null
  [[ $(theme current) != $start_theme ]] && theme set $start_theme >/dev/null 2>&1
  rift-cli execute workspace switch $start_ws >/dev/null
  log "restored"
}
trap restore EXIT INT TERM

barpanel demo on >/dev/null
rift-cli execute workspace switch $WS >/dev/null; sleep 0.5

# --- demo terminals (each opens on T by the app rule, then moves to workspace 3)
open_term() {   # title, command…
  local t=$1; shift
  local extra=(); [[ -n $BTOP_FONT ]] && extra=(-o 'font.size=12')
  (cd ~ && $A -T $t -o 'window.dimensions={columns=100,lines=30}' $extra -e zsh -lic "$*" >/dev/null 2>&1 &!)
  local id=""; for i in {1..40}; do id=$(wid $t); [[ -n $id ]] && break; sleep 0.15; done
  [[ -n $id ]] && rift-cli execute workspace move-window $WS $id >/dev/null
  rift-cli execute workspace switch $WS >/dev/null
  log "term $t → ws3 ($id)"; sleep 0.6
}
FF="fastfetch -s OS:Host:Kernel:Uptime:Packages:Shell:Terminal:CPU:GPU:Memory:Break:Colors"
open_term omx-demo-ff "sleep 2.5; clear; $FF; exec zsh -i"
open_term omx-demo-nvim "cd $REPO && nvim src/barpanel/Sources/Osd.swift"
BTOP_FONT=1 open_term omx-demo-btop "btop"
sleep 4   # Neovim plugins, btop's first samples

shot desktop 1

# --- panels
TRAY=$HOME/.config/sketchybar/plugins/tray.sh
for p in clock audio network bluetooth power display agents themes; do
  [[ $p == (bluetooth|display) ]] && { zsh $TRAY click; sleep 0.5; }
  barpanel toggle $p
  shot panel-$p 1.2
  barpanel close; sleep 0.4
  [[ $p == (bluetooth|display) ]] && { zsh $TRAY click; sleep 0.4; }
done

# --- launcher
omacast show; shot omacast-root 1
omacast query '2^10 + 15%'; shot omacast-calc 1
omacast query 'term'; shot omacast-search 1
omacast emoji; shot omacast-emoji 1
omacast theme; shot omacast-themes 1
omacast hide; sleep 0.5

# --- every theme on the demo desktop
for t in $(theme list | tr -d '* ' ); do
  theme set $t >/dev/null 2>&1
  shot theme-$t 2.5
done
log "done"
