#!/bin/bash
set -euo pipefail

if [ "$#" -lt 2 ] || [ "$#" -gt 3 ]; then
  echo "Usage: bash kokoro-narrate.sh <text-file> <output.wav> [voice-id]" >&2
  exit 2
fi
ROOT="${KOKORO_HOME:-$HOME/.local/share/video-demo-kokoro}"
INPUT="$1"
OUTPUT="$2"
VOICE="${3:-af_heart}"
test -r "$INPUT" || { echo "Cannot read text file: $INPUT" >&2; exit 1; }
test -x "$ROOT/venv/bin/python" && test -d "$ROOT/Kokoro-82M-bf16" || { echo "Run kokoro-setup.sh first." >&2; exit 1; }
test ! -e "$OUTPUT" || { echo "Output already exists: $OUTPUT" >&2; exit 1; }
test -d "$(dirname "$OUTPUT")" || { echo "Output directory does not exist." >&2; exit 1; }
TEXT="$(<"$INPUT")"
test -n "$TEXT" || { echo "Text file is empty." >&2; exit 1; }
TEMP="$(mktemp -d "${TMPDIR:-/tmp}/kokoro-narration.XXXXXX")"
trap 'rm -rf "$TEMP"' EXIT
HF_HUB_OFFLINE=1 "$ROOT/venv/bin/python" -m mlx_audio.tts.generate \
  --model "$ROOT/Kokoro-82M-bf16" --voice "$VOICE" --text "$TEXT" \
  --output_path "$TEMP" --file_prefix narration --join_audio
test -s "$TEMP/narration.wav" || { echo "No audio was generated." >&2; exit 1; }
mv -n "$TEMP/narration.wav" "$OUTPUT"
echo "Saved $OUTPUT (voice: $VOICE)"
