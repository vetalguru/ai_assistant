#!/usr/bin/env bash
# Checks that a model answers, through the ollama command in the container.
# Usage: scripts/test_model_docker.sh [MODEL], without MODEL it shows a menu.
# TIMEOUT is the time to wait in seconds, loading a big model takes a while.
set -euo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

TIMEOUT=${TIMEOUT:-120}
PROMPT="Hello, are you working?"

require_ollama
MODEL=$(choose_downloaded_model "${1:-}")

echo "Testing '$MODEL'..."
ANSWER=$(timeout "$TIMEOUT" docker compose exec -T ollama ollama run "$MODEL" "$PROMPT" </dev/null) ||
    die "'$MODEL' failed or did not answer in ${TIMEOUT}s."
[[ -n "$ANSWER" ]] || die "'$MODEL' gave an empty answer."

echo "✅ '$MODEL' answered:"
echo "$ANSWER"
