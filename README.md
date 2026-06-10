# scribe

On-device audio transcription CLI for macOS, built on Apple's Speech framework
(macOS 26 `SpeechAnalyzer`). No cloud, no API keys, no artificial length cap.

```
$ scribe meeting.m4a > meeting.txt
$ scribe --locale ja-JP interview.mp3 -o interview.txt
```

## Requirements

- macOS 26 or later
- Swift toolchain (Command Line Tools are enough; Xcode not required)

## Install

```
git clone https://github.com/tksohishi/scribe.git
cd scribe
./scripts/install-cli.sh   # builds and copies to ~/.local/bin/scribe
```

## Usage

```
usage: scribe [--locale <id>] [-o <path>] <audio-file>

options:
  --locale <id>        skip auto-detection and use this locale (any Apple
                       Speech locale; auto-detection considers the system's
                       preferred languages)
  -o, --output <path>  write the transcript to <path> instead of stdout
  -h, --help           show this help
```

The transcript goes to stdout; progress and the chosen locale go to stderr, so
piping stays clean. Input is anything CoreAudio reads: m4a, wav, mp3, aiff,
caf, and audio tracks inside mp4.

First use of a locale downloads Apple's on-device speech model (one-time;
fully offline afterwards).

## Language detection

Without `--locale`, scribe detects among your system's preferred languages
(System Settings → General → Language & Region). One preferred language: it's
used directly, no detection pass. Several: the first 25 seconds are previewed
with each language's transcriber and the recognition confidences compared,
cross-checked with NaturalLanguage. Everything runs on-device.

## Development

```
just test        # fast checks (core + CLI smoke)
just test-full   # everything, incl. speech and generated audio fixtures
just install
```

Test fixtures are synthesized on the fly with macOS `say`/`afconvert`; nothing
is bundled.

## Limitations

- Auto-detection only considers your system's preferred languages; use
  `--locale` for anything else.
- One locale per file: mixed-language audio resolves to the dominant language.
- Audio formats `SpeechAnalyzer` rejects natively are not converted yet and
  surface raw framework errors.

## License

MIT
