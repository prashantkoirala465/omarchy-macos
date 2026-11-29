#!/bin/sh
# Hide the bar while the visible workspace has a Rift-fullscreen window (like Omarchy).
if /opt/homebrew/bin/rift-cli query layout 2>/dev/null | grep -q '"is_fullscreen": *true'; then
  sketchybar --bar hidden=on
else
  sketchybar --bar hidden=off
fi
