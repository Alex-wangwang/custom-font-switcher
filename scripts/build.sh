#!/bin/sh
# Linux / macOS / Git Bash entry point for the shared Python builder.
set -eu
ROOT=$(cd "$(dirname "$0")/.." && pwd)
if command -v python3 >/dev/null 2>&1; then
  exec python3 "$ROOT/scripts/build.py" "$@"
fi
exec python "$ROOT/scripts/build.py" "$@"
