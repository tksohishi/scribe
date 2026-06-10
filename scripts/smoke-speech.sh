#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
source "$ROOT_DIR/scripts/swift-env.sh"

"$ROOT_DIR/scripts/generate-smoke-audio.sh"

swift build --cache-path "$SWIFTPM_CACHE_PATH" -c release --product ScribeSpeechSmokeTests

AUDIO_FILES=("$ROOT_DIR/tmp/smoke/en.aiff")
if [[ -f "$ROOT_DIR/tmp/smoke/ja.aiff" ]]; then
  AUDIO_FILES+=("$ROOT_DIR/tmp/smoke/ja.aiff")
fi

"$ROOT_DIR/.build/release/ScribeSpeechSmokeTests" "${AUDIO_FILES[@]}"
