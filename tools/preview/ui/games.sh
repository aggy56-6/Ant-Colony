#!/bin/bash
# tools/preview/ui/games.sh <out dir> <WxH[t]> <game> <seconds, comma separated> [skill] [seed]     a minigame in pictures
cd "$(dirname "$0")/../../.."
export PATH="$HOME/tools/bin:$PATH"
out=$1; work=$out/.work; mkdir -p "$work"
lune run tools/preview/ui/games "$work" "${@:2}" || exit 1
for f in "$work"/*.ui.json; do
  id=$(basename "$f" .ui.json)
  node tools/preview/render.mjs "$work/$id.world.json" "$work/$id.yard.png" --single --sky "#9fd3ee" $(cat "$work/$id.camera") || exit 1
  node tools/preview/ui/render.mjs "$f" "$out" --backdrop "$work/$id.yard.png" --zoom=${ZOOM:-1.6} | grep -v "^1 shots"
done
rm -r "$work"
