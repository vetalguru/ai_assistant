#!/bin/bash
set -euo pipefail

# Container and model settings
CONTAINER_NAME=ollama
TEST_PROMPT="Hello, are you working?"
TIMEOUT=5  # seconds to wait for response

# Check if container is running
if ! docker ps --format '{{.Names}}' | grep -q "^${CONTAINER_NAME}\$"; then
    echo "❌ Container '$CONTAINER_NAME' is not running."
    exit 1
fi

# List models available in the container
AVAILABLE_MODELS=$(docker exec "$CONTAINER_NAME" ollama list | awk 'NR>1 {print $1}')

if [ -z "$AVAILABLE_MODELS" ]; then
    echo "⚠️  No models available in the container."
    exit 1
fi

echo "Available models:"
i=1
declare -A MODEL_MAP
for m in $AVAILABLE_MODELS; do
    echo "$i) $m"
    MODEL_MAP[$i]=$m
    ((i++))
done

read -rp "Enter number of model to test [1-${#MODEL_MAP[@]}]: " CHOICE
SELECTED_MODEL=${MODEL_MAP[$CHOICE]:-}

if [ -z "$SELECTED_MODEL" ]; then
    echo "❌ Invalid selection."
    exit 1
fi

echo "Testing model '$SELECTED_MODEL'..."

# Send a test prompt to the model and capture output
OUTPUT=$(timeout ${TIMEOUT}s docker exec -i "$CONTAINER_NAME" ollama run "$SELECTED_MODEL" <<<"$TEST_PROMPT" || true)

if [ -z "$OUTPUT" ]; then
    echo "❌ Model '$SELECTED_MODEL' did not respond within ${TIMEOUT}s or failed."
else
    echo "✅ Model '$SELECTED_MODEL' responded successfully:"
    echo "--------------------------------------------"
    echo "$OUTPUT"
    echo "--------------------------------------------"
fi
