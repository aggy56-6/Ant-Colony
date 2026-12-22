#!/bin/bash
# Everything CI-worthy in one go: format, types, tests, build. Extra arguments go to the type checker as path filters.
cd "$(dirname "$0")/.."
export PATH="$HOME/tools/bin:$PATH"
status=0
stylua --check src tests tools >/dev/null 2>&1 || { echo "format: run 'stylua src tests tools'"; status=1; }
"$HOME/tools/antcheck/antcheck" --defs "$HOME/tools/roblox.d.luau" ReplicatedStorage/Shared=src/shared \
  ServerScriptService/Server=src/server StarterPlayer/StarterPlayerScripts/Client=src/client ${1:+-- "$@"} || status=1
lune run tests/run || status=1
mkdir -p .out && rojo build -o .out/game.rbxl >/dev/null || status=1
exit $status
