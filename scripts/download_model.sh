#!/bin/bash
set -euo pipefail

CONTAINER_NAME="ollama"

# Check if container is running
if ! docker ps --format '{{.Names}}' | grep -q "^${CONTAINER_NAME}$"; then
    echo "❌ Container '${CONTAINER_NAME}' is not running. Please start it first."
    exit 1
fi

# Available models
MODELS=("gemma3:12b" \
"gemma3:27b" \
"phi4", \
"mistral:7b" \
"gpt-oss:20b" \
)

echo "Select a model to download:"
for i in "${!MODELS[@]}"; do
    printf "%d) %s\n" $((i+1)) "${MODELS[$i]}"
done

read -rp "Enter number [1-${#MODELS[@]}]: " choice
if ! [[ "$choice" =~ ^[1-9][0-9]*$ ]] || (( choice < 1 || choice > ${#MODELS[@]} )); then
    echo "❌ Invalid choice"
    exit 1
fi

MODEL_NAME="${MODELS[$((choice-1))]}"

echo "⬇ Pulling model '${MODEL_NAME}' inside container '${CONTAINER_NAME}'..."
docker exec -it $CONTAINER_NAME ollama pull "$MODEL_NAME"

echo "✅ Model '${MODEL_NAME}' download finished."
