#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
GODOT_BIN="${GODOT_BIN:-godot}"
"$GODOT_BIN" --headless --path "$ROOT" --quit
"$GODOT_BIN" --headless --path "$ROOT" -- --smoke
