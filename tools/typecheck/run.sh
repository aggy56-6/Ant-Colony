#!/bin/bash
# Type-check all game code, or only paths containing one of the arguments.
cd "$(dirname "$0")/../.."
exec "$HOME/tools/antcheck/antcheck" --defs "$HOME/tools/roblox.d.luau" ReplicatedStorage/Shared=src/shared \
  ServerScriptService/Server=src/server StarterPlayer/StarterPlayerScripts/Client=src/client ReplicatedFirst/First=src/first ${1:+-- "$@"}
