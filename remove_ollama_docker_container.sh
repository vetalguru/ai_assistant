#!/bin/bash
set -euo pipefail

CONTAINER_NAME=ollama
VOLUME_NAME=ollama

echo "Stopping and removing container..."
if docker ps -a --format '{{.Names}}' | grep -q "^${CONTAINER_NAME}\$"; then
    docker stop "$CONTAINER_NAME" >/dev/null 2>&1 || true
    docker rm "$CONTAINER_NAME" >/dev/null 2>&1 || true
    echo "✅ Container $CONTAINER_NAME removed."
else
    echo "ℹ️ Container $CONTAINER_NAME not found."
fi

echo "Removing volume..."
if docker volume ls --format '{{.Name}}' | grep -q "^${VOLUME_NAME}\$"; then
    docker volume rm "$VOLUME_NAME" >/dev/null 2>&1 || true
    echo "✅ Volume $VOLUME_NAME removed."
else
    echo "ℹ️ Volume $VOLUME_NAME not found."
fi

echo "Removing image..."
if docker images -q ollama/ollama >/dev/null; then
    docker rmi ollama/ollama >/dev/null 2>&1 || true
    echo "✅ Image ollama/ollama removed."
else
    echo "ℹ️ Image ollama/ollama not found."
fi

echo "Pruning unused resources..."
docker system prune -f >/dev/null

echo "🎯 All done. Container, volume, and image removed."
