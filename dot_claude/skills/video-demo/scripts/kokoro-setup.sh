#!/bin/bash
set -euo pipefail

ROOT="${KOKORO_HOME:-$HOME/.local/share/video-demo-kokoro}"
MODEL_REVISION="a71e4d38b236d968966a2002c4c895dbd12b1c3c"
command -v uv >/dev/null || { echo "Install uv first: https://docs.astral.sh/uv/" >&2; exit 1; }
mkdir -p "$ROOT"
if [ ! -x "$ROOT/venv/bin/python" ]; then
  uv venv --python 3.12 "$ROOT/venv"
fi
uv pip install --python "$ROOT/venv/bin/python" 'mlx-audio==0.6.12' 'misaki[en]==0.9.4'
uv pip uninstall --python "$ROOT/venv/bin/python" spacy-curated-transformers
uv pip install --python "$ROOT/venv/bin/python" 'https://github.com/explosion/spacy-models/releases/download/en_core_web_sm-3.8.0/en_core_web_sm-3.8.0-py3-none-any.whl'
"$ROOT/venv/bin/python" -c 'from huggingface_hub import snapshot_download; import sys; snapshot_download("mlx-community/Kokoro-82M-bf16", revision=sys.argv[1], local_dir=sys.argv[2])' "$MODEL_REVISION" "$ROOT/Kokoro-82M-bf16"
echo "Kokoro is ready in $ROOT"
