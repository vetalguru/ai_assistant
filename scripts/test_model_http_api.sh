#!/usr/bin/env bash
# Checks that a model answers, through the HTTP API. Needs curl and jq.
# Usage: scripts/test_model_http_api.sh [MODEL], without MODEL it shows a menu.
# TIMEOUT is the time to wait in seconds, loading a big model takes a while.
set -euo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

TIMEOUT=${TIMEOUT:-120}
PROMPT="Hello, are you working?"

for TOOL in curl jq; do
    command -v "$TOOL" >/dev/null || die "$TOOL is not installed."
done

require_ollama
# Compose knows the port, also when .env changes it.
API_URL="http://$(docker compose port ollama 11434)/api/generate"
MODEL=$(choose_downloaded_model "${1:-}")

echo "Testing '$MODEL' at $API_URL..."
REQUEST=$(jq -n --arg model "$MODEL" --arg prompt "$PROMPT" \
    '{model: $model, prompt: $prompt, stream: false, options: {num_predict: 100}}')
RESPONSE=$(curl -sS --max-time "$TIMEOUT" -H "Content-Type: application/json" \
    -d "$REQUEST" "$API_URL") || die "No answer from the API in ${TIMEOUT}s."

ERROR=$(jq -r '.error // empty' <<<"$RESPONSE")
[[ -z "$ERROR" ]] || die "The API returned an error: $ERROR"
# Reasoning models can spend all 100 tokens on thinking, that counts as well.
ANSWER=$(jq -r 'if (.response // "") != "" then .response else .thinking // empty end' <<<"$RESPONSE")
[[ -n "$ANSWER" ]] || die "'$MODEL' gave an empty answer."

echo "✅ '$MODEL' answered:"
echo "$ANSWER"
