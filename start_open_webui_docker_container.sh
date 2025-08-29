#!/bin/bash
# Script to run Open WebUI with GPU support via Docker

set -euo pipefail

# Options
CONTAINER_NAME="open-webui"
IMAGE="ghcr.io/open-webui/open-webui:latest"
HOST_PORT=3001
CONTAINER_PORT=8080
OLLAMA_HOST_IP=172.17.0.2
AUTO_REMOVE=true

# Data volume (persist config and data)
DATA_DIR="$HOME/open-webui-data"

# Check if docker is installed
if ! command -v docker &> /dev/null; then
  echo "Error: Docker is not installed. Please install Docker before running this script."
  exit 1
fi

# Create data directory if it doesn't exist
mkdir -p "$DATA_DIR"

echo "🚀 Starting Open WebUI with GPU support..."
echo "  Container: $CONTAINER_NAME"
echo "  Image:     $IMAGE"
echo "  Data dir:  $DATA_DIR"
echo "  Port:      http://localhost:$HOST_PORT"

# Stop and remove old container if it exists
if [ "$AUTO_REMOVE" = true ] && docker ps -a --format '{{.Names}}' | grep -q "^${CONTAINER_NAME}\$"; then
    echo "🛑 Stopping and removing old container..."
    if ! docker stop "$CONTAINER_NAME"; then
        echo "Error: Failed to stop container '$CONTAINER_NAME'."
        exit 1
    fi
    if ! docker rm "$CONTAINER_NAME"; then
        echo "Error: Failed to remove container '$CONTAINER_NAME'."
        exit 1
    fi
fi

# Run container with GPU support
echo "▶️ Running container..."
docker run -d \
  --name "$CONTAINER_NAME" \
  --gpus all \
  -p ${HOST_PORT}:${CONTAINER_PORT} \
  -e OLLAMA_BASE_URL=http://${OLLAMA_HOST_IP}:11434 \
  "$IMAGE"

# Wait for 10 seconds before exiting the script
sleep 10

echo "✅ Open WebUI started successfully."
echo "👉 Open in browser: http://localhost:$HOST_PORT"
