#!/bin/bash
# tools/preview/ui/walk.sh <out dir> [WxH[t]] [pattern] [lesson]     the first minutes, or a walkthrough, as pictures, one per step, with their words
cd "$(dirname "$0")/../../.."
export PATH="$HOME/tools/bin:$PATH"
out=$1; work=$out/.work; mkdir -p "$work"
lune run tools/preview/ui/walk "$work" "${2:-812x375t}" $3 $4 || exit 1
for f in "$work"/*.ui.json; do
  id=$(basename "$f" .ui.json)
  node tools/preview/render.mjs "$work/$id.world.json" "$work/$id.yard.png" --single --sky "#9fd3ee" $(cat "$work/$id.camera") || exit 1
  node tools/preview/ui/render.mjs "$f" "$out" --backdrop "$work/$id.yard.png" --zoom=${ZOOM:-1.6} | grep -v "^1 shots"
  cp "$work/$id.txt" "$out/"
done
rm -r "$work"
