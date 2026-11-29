#!/bin/zsh
# Omarchy's network glyphs: Wi-Fi signal bars, ethernet, or disconnected.
icon=$("$HOME/.local/bin/barpanel" wifi-icon 2>/dev/null)
if [[ $icon == $'\U000f092e' ]] && route -n get default 2>/dev/null | grep -q interface; then icon=$'\U000f0200'; fi
sketchybar --set wifi icon="$icon"
