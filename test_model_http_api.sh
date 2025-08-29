#!/bin/bash
set -euo pipefail

# Container and API settings
CONTAINER_NAME=ollama
API_URL="http://localhost:11434/api/generate"
TEST_PROMPT="Hello, are you working?"
WAIT_TIMEOUT=60

# Check if container is running
if ! docker ps --format '{{.Names}}' | grep -q "^${CONTAINER_NAME}\$"; then
    echo "❌ Container '$CONTAINER_NAME' is not running."
    exit 1
fi

# Wait for API to be ready
echo "Waiting for API to be ready..."
SECONDS_WAITED=0
until curl -s "$API_URL" -o /dev/null || [ $SECONDS_WAITED -ge $WAIT_TIMEOUT ]; do
    sleep 2
    SECONDS_WAITED=$((SECONDS_WAITED+2))
done

if [ $SECONDS_WAITED -ge $WAIT_TIMEOUT ]; then
    echo "❌ API did not become ready within $WAIT_TIMEOUT seconds."
    exit 1
fi
echo "✅ API is ready."

# Get available models from the container
AVAILABLE_MODELS=$(docker exec "$CONTAINER_NAME" ollama list | awk 'NR>1 {print $1}')

if [ -z "$AVAILABLE_MODELS" ]; then
    echo "⚠️ No models available in the container."
    exit 1
fi

# Interactive model selection
echo "Available models:"
i=1
declare -A MODEL_MAP
while read -r m; do
    echo "$i) $m"
    MODEL_MAP[$i]=$m
    ((i++))
done <<< "$AVAILABLE_MODELS"

read -rp "Enter number of model to test [1-${#MODEL_MAP[@]}]: " CHOICE
SELECTED_MODEL=${MODEL_MAP[$CHOICE]:-}

if [ -z "$SELECTED_MODEL" ]; then
    echo "❌ Invalid selection."
    exit 1
fi

echo "Testing model '$SELECTED_MODEL' via HTTP..."

# Send test prompt and collect streamed response
RESPONSE=$(curl -s -N -X POST "$API_URL" \
    -H "Content-Type: application/json" \
    -d "{\"model\":\"$SELECTED_MODEL\",\"prompt\":\"$TEST_PROMPT\",\"max_tokens\":100}" \
    | grep -oP '"response":"\K[^"]+' | tr -d '\n')

if [ -z "$RESPONSE" ]; then
    echo "❌ Model '$SELECTED_MODEL' did not respond or failed."
else
    echo "✅ Model '$SELECTED_MODEL' responded successfully:"
    echo "--------------------------------------------"
    echo "$RESPONSE"
    echo "--------------------------------------------"
fi
