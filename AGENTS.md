# AGENTS.md

## Overview

`scribe`: macOS CLI that transcribes audio files on-device via Apple Speech
(macOS 26 `SpeechAnalyzer`), with no length cap.

## Commands

- `just test` — fast checks (core + CLI smoke, ~30s)
- `just test-full` — everything incl. speech + real-audio fixtures (slow; run before committing engine changes)
- `just install` — release build → `~/.local/bin/scribe`
- Build env: only Command Line Tools installed (no Xcode). `swift build` works; `xcodebuild` does not. Scripts source `scripts/swift-env.sh` for cache paths.

## Speech framework gotchas (settled empirically; do not re-litigate)

- File-based `SpeechAnalyzer` needs **no TCC/speech authorization**. A bare
  ad-hoc-signed binary transcribes fine. Don't add Info.plist/bundle plumbing
  for permissions.
- `finalizeAndFinish(through:)` with `finishAfterFile: false` **hangs forever**
  if the cutoff is at/past the last audio sample. Files shorter than the
  preview window must use `finishAfterFile: true` (see `LanguageDetector.preview`).
- `SpeechTranscriber.results` buffers results emitted before the consumer
  attaches. Subscribing after `analyzer.start()` is safe; don't "fix" it.
- `SpeechAnalyzer` does not honor Swift task cancellation on its own. The
  pattern is `withTaskCancellationHandler` + `cancelAndFinishNow()` +
  `Task.checkCancellation()` after the results loop (a cancelled analyzer ends
  the stream without throwing).
- `AVAudioFile` reads audio tracks out of video containers; video `.mp4` input
  works (verified manually; fixtures only cover audio-only `.mp4`).
- `SpeechAnalyzer` does not transparently convert input formats. The
  converted-buffer fallback (`bestAvailableAudioFormat` + `AVAudioConverter` +
  `start(inputSequence:)`) is still unimplemented; odd formats surface raw
  framework errors.
- No-length-cap verified: a 77.7-min file transcribed completely (all 215
  repeated paragraphs present; ~2.4 min warm, ~8 min cold).

## Design decisions

- Detection candidates derive from `Locale.preferredLanguages` (mapped to
  supported speech locales, en-US fallback). A single candidate skips the
  preview machinery entirely; multiple candidates are ALL previewed and need
  ALL their models; this is inherent to confidence comparison. Per-candidate
  asset failures soften to `lastError`, never abort the loop.
- On NL/speech-confidence disagreement, keep the speech-confidence winner and
  log; NL never overrides the pick.
- Transcript → stdout, progress → stderr, exit 64 usage / 1 runtime. Keep
  stdout pipe-clean.

## Fixtures & tests

- All committed fixtures are generated (`scripts/generate-smoke-audio.sh`: `say`
  plus `afconvert` container fan-out, cached in `tmp/smoke/`). Assert keyword
  containment, never exact transcript match: numbers and styling get
  re-formatted by the recognizer (`15万` → `150,000`).
- Japanese fixtures may legitimately not exist (machine without a Japanese
  voice); scripts must guard, not assume.

## Boundaries

- Smoke-test mains and scripts own test logic; the `justfile` is dispatch only.
- Don't add external package dependencies; hand-rolled arg parsing is intentional.
