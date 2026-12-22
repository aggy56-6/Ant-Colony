#!/bin/bash
# Installs everything needed to check this repo outside Studio (needs cargo, cmake, node, python3). Tools land in ~/tools.
# "tools/setup.sh types" builds only the type checker, as CI does.
set -euo pipefail
cd "$(dirname "$0")/.."
T="$HOME/tools"; mkdir -p "$T/look" "$T/bin"
fetch() { [ -d "$T/look/$1-$2" ] || curl -fsSL "https://static.crates.io/crates/$1/$1-$2.crate" | tar xz -C "$T/look"; }
fetch luau-analyze 0.0.1   # carries Luau's Analysis sources
fetch luck_stdlib 0.7.0    # carries the Roblox API as a Luau definition file
python3 tools/typecheck/patch_defs.py "$T/look/luck_stdlib-0.7.0/stdlib_data/roblox.d.luau" "$T/roblox.d.luau"
cmake -S tools/typecheck -B "$T/antcheck" -DLUAU="$T/look/luau-analyze-0.0.1/luau" >/dev/null
cmake --build "$T/antcheck" -j4
[ "${1:-}" = types ] && exit 0
python3 tools/typecheck/make_api.py "$T/roblox.d.luau" tests/harness/api.json
for spec in "stylua --features luau" "rojo" "lune"; do
  set -- $spec
  [ -x "$T/bin/$1" ] || cargo install --locked --root "$T" "$@"
done
(cd tools/preview && npm i --silent)
echo "Done. Add $T/bin to PATH, then run tools/check.sh"
