#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
source "$ROOT_DIR/scripts/swift-env.sh"

"$ROOT_DIR/scripts/generate-smoke-audio.sh"

swift build --cache-path "$SWIFTPM_CACHE_PATH" -c release --product scribe
SCRIBE="$ROOT_DIR/.build/release/scribe"
OUT_FILE="$ROOT_DIR/tmp/smoke/cli-out.txt"

fail() {
  echo "smoke-cli: $1" >&2
  exit 1
}

"$SCRIBE" --version | rg -q "^scribe [0-9]" || fail "expected --version to print a version"

STDOUT_TEXT="$("$SCRIBE" --locale en-US "$ROOT_DIR/tmp/smoke/en.aiff" 2>/dev/null)"
[[ -n "$STDOUT_TEXT" ]] || fail "expected non-empty transcript on stdout"

if [[ -f "$ROOT_DIR/tmp/smoke/ja.aiff" ]]; then
  rm -f "$OUT_FILE"
  "$SCRIBE" --locale ja-JP -o "$OUT_FILE" "$ROOT_DIR/tmp/smoke/ja.aiff" >/dev/null 2>&1
  [[ -s "$OUT_FILE" ]] || fail "expected -o to write a non-empty transcript file"
else
  echo "smoke-cli: no Japanese fixture; skipped -o check" >&2
fi

if "$SCRIBE" "$ROOT_DIR/tmp/smoke/does-not-exist.m4a" >/dev/null 2>&1; then
  fail "expected nonzero exit for missing file"
fi

if "$SCRIBE" --bogus >/dev/null 2>&1; then
  fail "expected nonzero exit for unknown option"
fi

echo "scribe CLI smoke tests passed"
