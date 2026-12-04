#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR"

PYTHON_BIN="${PATCH_BEYOND_PYTHON:-python}"
if [[ -x "$ROOT_DIR/.venv/Scripts/python.exe" ]]; then
	PYTHON_BIN="$ROOT_DIR/.venv/Scripts/python.exe"
fi
GODOT_BIN="${GODOT_BIN:-godot}"
PORT="${PATCH_BEYOND_API_PORT:-8765}"

if ! command -v "$GODOT_BIN" >/dev/null 2>&1; then
	echo "Godot 4 was not found. Set GODOT_BIN to its executable path." >&2
	exit 1
fi

"$PYTHON_BIN" -m patch_beyond.api --port "$PORT" &
API_PID=$!

cleanup() {
	kill "$API_PID" 2>/dev/null || true
	wait "$API_PID" 2>/dev/null || true
}
trap cleanup EXIT INT TERM

sleep 1
if ! kill -0 "$API_PID" 2>/dev/null; then
	echo "The local Python API failed to start." >&2
	exit 1
fi

"$GODOT_BIN" --path client/godot
