#!/bin/bash
# round-1.sh [samples] [scale] [shots...]   Rebuilds the first round of thumbnails in .out/round-1/docs/thumbnails, with the
# models and scripts of the commit that made them. The pictures in docs/thumbnails are left alone.
cd "$(dirname "$0")/../../.." || exit 1
commit=5342a23 at=.out/round-1
rm -rf "$at" && mkdir -p "$at"
git archive "$commit" src tests tools docs/thumbnails | tar x -C "$at" || exit 1 # a shallow clone needs: git fetch --unshallow
ln -s "$(realpath tools/preview/node_modules)" "$at/tools/preview/node_modules"
cd "$at" || exit 1
bash tools/preview/thumbnails/all.sh "${1:-32}" "${2:-1}" "${@:3}" && node tools/preview/thumbnails/compose.mjs && python3 tools/preview/thumbnails/compress.py
