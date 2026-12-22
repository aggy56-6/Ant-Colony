#!/bin/bash
# Format, types, tests, build. Run before every push.
cd "$(dirname "$0")/.."
export PATH="$HOME/tools/bin:$PATH"
status=0
stylua --check src tests tools >/dev/null 2>&1 || { echo "format: run 'stylua src tests tools'"; status=1; }
tools/typecheck/run.sh || status=1
lune run tests/run || status=1
mkdir -p .out && rojo build -o .out/game.rbxl >/dev/null || status=1
exit $status
