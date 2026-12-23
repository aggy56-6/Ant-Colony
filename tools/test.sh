#!/bin/bash
# Every spec file in its own process, four at a time: the same tests as `lune run tests/run`, in a third of the time.
# tools/test.sh [filter]   filter = part of a path, such as "war" or "tests/unit"
cd "$(dirname "$0")/.."
export PATH="$HOME/tools/bin:$PATH"
logs=$(mktemp -d); trap 'rm -rf "$logs"' EXIT
# the slowest first, so that none of them is left running alone at the end
slow="perf bots.spec amber.spec ui.spec keepers fit_"
list=$(find tests -name '*.spec.luau' | grep -F -- "${1:-}" | sort)
[ -n "$list" ] || { echo "no spec matches '$1'"; exit 1; }
for s in $slow; do echo "$list" | grep -F "$s"; done > "$logs/order"
echo "$list" >> "$logs/order"
awk '!seen[$0]++' "$logs/order" | xargs -P "${JOBS:-4}" -I{} sh -c '
  log="$1/$(echo "$2" | tr / _).log"
  lune run tests/run "$2" > "$log" 2>&1 || { echo "FAILED $2"; cat "$log"; touch "$1/bad"; }' _ "$logs" {}
cat "$logs"/*.log | awk '/ passed, .* failed$/ { p += $1; f += $3 } END { print p " passed, " f " failed" }'
[ ! -e "$logs/bad" ]
