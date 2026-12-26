#!/bin/bash
set -euo pipefail

# Container settings
CONTAINER_NAME=ollama
DOCKER_IMAGE=ollama/ollama
HOST_PORT=11434
CONTAINER_PORT=11434

# Check if container already exists
if docker ps -a --format '{{.Names}}' | grep -q "^${CONTAINER_NAME}$"; then
  echo "Container '$CONTAINER_NAME' already exists. Stopping and removing..."
  docker stop "$CONTAINER_NAME"
  if [ $? -ne 0 ]; then
    echo "Error: Failed to stop container '$CONTAINER_NAME'."
    exit 1
  fi
  docker rm "$CONTAINER_NAME"
  if [ $? -ne 0 ]; then
    echo "Error: Failed to remove container '$CONTAINER_NAME'."
    exit 1
  fi
fi

# Start container in detached mode
echo "Starting container '$CONTAINER_NAME'..."
docker run -d \
    --gpus=all \
    -v ollama:/root/.ollama \
    -p ${HOST_PORT}:${CONTAINER_PORT} \
    --name "$CONTAINER_NAME" \
    "$DOCKER_IMAGE"
if [ $? -ne 0 ]; then
  echo "Error: Failed to start container '$CONTAINER_NAME'."
  exit 1
fi

# Wait for the container to become ready (give it some time)
echo "Waiting for container to start..."
sleep 10 # Increased wait time

# Get available models inside container
MODELS=$(docker exec "$CONTAINER_NAME" ollama list | awk 'NR>1 {print $1}')
if [ -z "$MODELS" ]; then
  echo "⚠️  No models available inside the container.  You may need to pull some models first (ollama pull <model_name>)."
  exit 1
fi

# Display models for selection
echo "Select a model to run interactively:"
i=1
declare -A MODEL_MAP
for m in $MODELS; do
    echo "$i) $m"
    MODEL_MAP[$i]=$m
    ((i++))
done

# Read user choice with input validation
while true; do
  read -rp "Enter number [1-${#MODEL_MAP[@]}]: " CHOICE
  if [[ ! "$CHOICE" =~ ^[0-9]+$ ]]; then
    echo "Invalid input. Please enter a number."
  elif (( CHOICE < 1 || CHOICE > ${#MODEL_MAP[@]} )); then
    echo "Invalid selection. Please enter a number between 1 and ${#MODEL_MAP[@]}."
  else
    break
  fi
done

SELECTED_MODEL=${MODEL_MAP[$CHOICE]:-}
if [ -z "$SELECTED_MODEL" ]; then
    echo "❌ Invalid selection."
    exit 1
fi

# Launch the selected model interactively
echo "🔹 Launching model '$SELECTED_MODEL' interactively..."
docker exec -it "$CONTAINER_NAME" ollama run "$SELECTED_MODEL"
