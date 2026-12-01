#!/bin/zsh
# export.zsh [raw-dir] — turns capture.zsh's full-screen shots into docs/images: the desktop as the
# README hero, panels and launcher cropped to just the panel (found by comparing each shot with the
# plain desktop), and every theme as a smaller JPEG.
set -e
H=${0:A:h}; RAW=${1:-$H/raw}; IMG=${H:h:h}/docs/images
BBOX=${TMPDIR:-/tmp}/omarchy-bbox
[[ -x $BBOX && $BBOX -nt $H/bbox.swift ]] || swiftc -O -o $BBOX $H/bbox.swift
mkdir -p $IMG/panels $IMG/launcher $IMG/themes
crop() {   # shot out max-size
  local x y w h; read x y w h <<< "$($BBOX $RAW/desktop.png $RAW/$1.png)"
  sips -c $h $w --cropOffset $y $x $RAW/$1.png --out $2 >/dev/null
  sips -Z $3 $2 >/dev/null
}
sips -Z 2400 -s format jpeg -s formatOptions 82 $RAW/desktop.png --out $IMG/desktop.jpg >/dev/null
for p in clock audio network bluetooth power display agents; do crop panel-$p $IMG/panels/$p.png 1100; done
# The theme picker dims the whole screen, so it's cropped to the centred card instead
sips -c 1340 1640 --cropOffset 360 600 $RAW/panel-themes.png --out $IMG/panels/themes.png >/dev/null
sips -Z 1100 $IMG/panels/themes.png >/dev/null
for p in root calc search emoji themes; do crop omacast-$p $IMG/launcher/$p.png 1400; done
for f in $RAW/theme-*.png; do
  n=${f:t:r}; sips -Z 1200 -s format jpeg -s formatOptions 68 $f --out $IMG/themes/${n#theme-}.jpg >/dev/null
done
du -sh $IMG
