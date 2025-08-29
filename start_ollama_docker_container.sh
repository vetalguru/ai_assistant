#!/bin/bash

set -euo pipefail

CONTAINER_PORT=11434
HOST_PORT=11434
CONTAINER_NAME=ollama

# Remove existing container if exists
if docker ps -a --format '{{.Names}}' | grep -q "^${CONTAINER_NAME}\$"; then
    echo "Container $CONTAINER_NAME already exists. Stopping and removing..."
    docker stop "$CONTAINER_NAME" >/dev/null 2>&1 || true
    docker rm "$CONTAINER_NAME" >/dev/null 2>&1 || true
fi

# Run new container
echo "Starting container $CONTAINER_NAME..."
docker run \
    -d \
    --gpus=all \
    --restart unless-stopped \
    -v ollama:/root/.ollama \
    -p ${HOST_PORT}:${CONTAINER_PORT} \
    --name ${CONTAINER_NAME} ollama/ollama

# Wait until container is ready (max 30s)
echo "Waiting for container to become ready..."
for i in {1..30}; do
    HTTP_CODE=$(curl -s -o /dev/null -w "%{http_code}" "http://localhost:${HOST_PORT}" || true)
    if [[ "$HTTP_CODE" == "200" ]]; then
        echo "✅ Container started and accessible at http://localhost:${HOST_PORT}"
        exit 0
    fi
    sleep 1
done

echo "❌ Container started but did not respond with 200 OK at http://localhost:${HOST_PORT}"
docker logs "$CONTAINER_NAME" | tail -n 20
exit 1

