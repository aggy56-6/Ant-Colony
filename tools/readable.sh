#!/bin/bash
# What cannot be read, on every screen at every size: `lune run tools/readable` for each size, three at a time.
# tools/readable.sh [name patterns, comma separated]
cd "$(dirname "$0")/.."
export PATH="$HOME/tools/bin:$PATH"
printf '%s\n' 667x375t 812x375t 844x390t 1024x768t 960x540 1366x768 1920x1080 390x844t 375x667t 360x800t |
  xargs -P "${JOBS:-3}" -I{} lune run tools/readable "${1:-}" {}
