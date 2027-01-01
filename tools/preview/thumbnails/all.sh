#!/bin/bash
# all.sh <samples> <scale> [shots...]   Export the sets and render them to .out/thumbs/. For the final pictures:
#   all.sh 24 1 poorreal hivereal cityreal bossreal duelreal heistreal rainreal marketreal titanreal queensreal phoenixreal swarmreal eggreal && ROUND=9 node compose.mjs && python3 compress.py 9   -> docs/thumbnails/round-9/
#   all.sh 24 1 stampede poor && all.sh 24 1.2 clash pour && ROUND=8 node compose.mjs && python3 compress.py 8   -> docs/thumbnails/round-8/
#   all.sh 24 1 climb city poor hive siege && ROUND=7 node compose.mjs && python3 compress.py 7   -> docs/thumbnails/round-7/
#   all.sh 24 1 legion tiny towers ladder first && ROUND=6 node compose.mjs && python3 compress.py 6   -> docs/thumbnails/round-6/
#   all.sh 32 1 fall noob pov iconbroke iconking iconscream iconqueen iconvenom && ROUND=5 node compose.mjs && python3 compress.py 5   -> docs/thumbnails/round-5/
#   all.sh 32 1 future grow storm rivals && ROUND=4 node compose.mjs && python3 compress.py 4   -> docs/thumbnails/round-4/
#   all.sh 32 1 start treasure chase steal rich && node compose.mjs && python3 compress.py   -> docs/thumbnails/round-3/
#   all.sh 32 1 && ROUND=2 node compose.mjs && python3 compress.py 2   -> docs/thumbnails/round-2/
# The first round (docs/thumbnails/*.png) shows older models: round-1.sh rebuilds it.
cd "$(dirname "$0")/../../.." || exit 1
mkdir -p .out/thumbs
n=${1:-32} k=${2:-1}; shift 2
for s in ${@:-start empire boss versus rarity iconjoy iconrage}; do
	set=$(sed -n "s/^  $s: { set: \"\([a-z]*\)\".*/\1/p" tools/preview/thumbnails/shots.mjs) # some shots share a set
	lune run tools/preview/export ".out/thumbs/$set.json" ../thumbnails/scene "$set" >/dev/null || exit 1
	node tools/preview/thumbnails/render.mjs "$s" "$n" "$k" 2>&1 | tail -4
done
