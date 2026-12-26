#!/usr/bin/env bash
# Opens a chat with a model in the terminal.
# Usage: scripts/run_model.sh [MODEL], without MODEL it shows a menu.
set -euo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

require_ollama
MODEL=$(choose_downloaded_model "${1:-}")

echo "🔹 Starting '$MODEL', type /bye to leave."
in_ollama ollama run "$MODEL"
