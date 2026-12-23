#!/bin/bash
# all.sh <samples> <scale> [shots...]   Export the sets and render them to .out/thumbs/
cd "$(dirname "$0")/../../.." || exit 1
mkdir -p .out/thumbs
n=$1 k=$2; shift 2
for s in ${@:-start empire boss picnic cookie iconjoy iconrage}; do
	lune run tools/preview/export ".out/thumbs/$s.json" ../thumbnails/scene "$s" >/dev/null || exit 1
	node tools/preview/thumbnails/render.mjs "$s" "$n" "$k" 2>&1 | tail -4
done
