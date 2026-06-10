#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
source "$ROOT_DIR/scripts/swift-env.sh"

echo "== Build release =="
swift build --cache-path "$SWIFTPM_CACHE_PATH" -c release

echo "== Core smoke =="
"$ROOT_DIR/scripts/test-core.sh"

echo "== Speech smoke =="
"$ROOT_DIR/scripts/smoke-speech.sh"

echo "== CLI smoke =="
"$ROOT_DIR/scripts/smoke-cli.sh"

echo "== Fixture smoke =="
"$ROOT_DIR/scripts/smoke-fixtures.sh"

echo "Scribe default smoke passed"
