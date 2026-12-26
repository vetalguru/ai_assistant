#!/usr/bin/env bash
# Downloads a model into Ollama.
# Usage: scripts/download_model.sh [MODEL], without MODEL it shows a menu.
set -euo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

# Suggestions for the menu, any name from https://ollama.com/library works.
MODELS=(
    "gemma3:12b"
    "gemma3:27b"
    "phi4"
    "mistral:7b"
    "gpt-oss:20b"
)

require_ollama
MODEL=${1:-}
if [[ -z "$MODEL" ]]; then
    MODEL=$(choose_model "${MODELS[@]}") || die "No model selected."
fi

echo "⬇ Downloading '$MODEL'..."
in_ollama ollama pull "$MODEL"
echo "✅ '$MODEL' is ready."
