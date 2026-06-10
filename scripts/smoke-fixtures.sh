#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
source "$ROOT_DIR/scripts/swift-env.sh"

"$ROOT_DIR/scripts/generate-smoke-audio.sh"

swift build --cache-path "$SWIFTPM_CACHE_PATH" -c release --product scribe
SCRIBE="$ROOT_DIR/.build/release/scribe"
SMOKE_DIR="$ROOT_DIR/tmp/smoke"
STDERR_LOG="$SMOKE_DIR/fixtures-stderr.log"

fail() {
  echo "smoke-fixtures: $1" >&2
  exit 1
}

# Keywords are nouns from the generation scripts; numbers and styling get
# re-formatted by the recognizer, so assert plain words only.
expect_keywords() {
  local transcript="$1"
  shift
  local keyword
  for keyword in "$@"; do
    [[ "$transcript" == *"$keyword"* ]] || fail "transcript missing keyword: $keyword"
  done
}

# Container coverage: same English clip via m4a and mp4.
for container in m4a mp4; do
  TRANSCRIPT="$("$SCRIBE" --locale en-US "$SMOKE_DIR/en.$container" 2>/dev/null)"
  expect_keywords "$TRANSCRIPT" "English"
done

# Long Japanese clip: auto-detection past the 25s preview window.
# Detection candidates come from the system's preferred languages, so the
# ja_JP assertion only holds when Japanese is among them.
if [[ -f "$SMOKE_DIR/ja-long.aiff" ]] && defaults read -g AppleLanguages | rg -q '"ja'; then
  TRANSCRIPT="$("$SCRIBE" "$SMOKE_DIR/ja-long.aiff" 2>"$STDERR_LOG")"
  rg -q "^locale: ja_JP$" "$STDERR_LOG" || fail "auto-detection did not pick ja_JP for ja-long.aiff"
  expect_keywords "$TRANSCRIPT" "天気予報" "図書館" "新幹線"
else
  echo "smoke-fixtures: no Japanese voice or ja not preferred; skipped ja-long checks" >&2
fi

echo "scribe fixture smoke tests passed"
