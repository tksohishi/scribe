#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
SMOKE_DIR="$ROOT_DIR/tmp/smoke"

mkdir -p "$SMOKE_DIR"

JA_LONG_TEXT="今日の天気予報によると、午後から雨が降るそうです。傘を持って出かけたほうが良さそうですね。\
先週の土曜日、私は図書館へ行って、歴史の本を三冊借りました。帰り道に商店街のパン屋へ寄って、焼きたてのパンを買いました。\
来月は新幹線に乗って京都へ旅行に行く予定です。お寺や庭園をゆっくり見て回り、美味しい料理も楽しみたいと思います。\
旅行の計画を立てるのは、いつも楽しい時間です。"

if [[ ! -f "$SMOKE_DIR/en.aiff" ]]; then
  say -o "$SMOKE_DIR/en.aiff" "Scribe smoke test English transcript."
fi
echo "$SMOKE_DIR/en.aiff"

# Container fan-out from the English clip (audio-only .m4a and .mp4).
if [[ ! -f "$SMOKE_DIR/en.m4a" ]]; then
  afconvert -f m4af -d aac "$SMOKE_DIR/en.aiff" "$SMOKE_DIR/en.m4a"
fi
echo "$SMOKE_DIR/en.m4a"

if [[ ! -f "$SMOKE_DIR/en.mp4" ]]; then
  afconvert -f mp4f -d aac "$SMOKE_DIR/en.aiff" "$SMOKE_DIR/en.mp4"
fi
echo "$SMOKE_DIR/en.mp4"

if [[ -f "$SMOKE_DIR/ja.aiff" && -f "$SMOKE_DIR/ja-long.aiff" ]]; then
  echo "$SMOKE_DIR/ja.aiff"
  echo "$SMOKE_DIR/ja-long.aiff"
  exit 0
fi

JP_VOICE=""
if say -v '?' | grep -q '^Kyoko[[:space:]]'; then
  JP_VOICE="Kyoko"
elif say -v '?' | grep -q '^O-ren[[:space:]]'; then
  JP_VOICE="O-ren"
else
  JP_VOICE="$(say -v '?' | awk '$2 == "ja_JP" { print $1; exit }' || true)"
fi

if [[ -z "$JP_VOICE" ]]; then
  echo "No Japanese system voice found; skipped Japanese fixtures." >&2
  exit 0
fi

if [[ ! -f "$SMOKE_DIR/ja.aiff" ]]; then
  say -v "$JP_VOICE" -o "$SMOKE_DIR/ja.aiff" "日本語のスモークテストです。"
fi
echo "$SMOKE_DIR/ja.aiff"

# Long clip (>25s) so language detection takes the mid-file finalize path.
if [[ ! -f "$SMOKE_DIR/ja-long.aiff" ]]; then
  say -v "$JP_VOICE" -o "$SMOKE_DIR/ja-long.aiff" "$JA_LONG_TEXT"
fi
echo "$SMOKE_DIR/ja-long.aiff"
