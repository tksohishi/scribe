#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
source "$ROOT_DIR/scripts/swift-env.sh"

swift build --cache-path "$SWIFTPM_CACHE_PATH" -c release --product ScribeCoreSmokeTests
"$ROOT_DIR/.build/release/ScribeCoreSmokeTests"
