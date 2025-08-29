#!/bin/bash
set -euo pipefail

CONTAINER_NAME=ollama

echo "🛑 Attempting to stop container: $CONTAINER_NAME"

if docker ps --format '{{.Names}}' | grep -q "^${CONTAINER_NAME}\$"; then
    docker stop --timeout 10 "$CONTAINER_NAME"
    echo "✅ Container $CONTAINER_NAME stopped."
elif docker ps -a --format '{{.Names}}' | grep -q "^${CONTAINER_NAME}\$"; then
    echo "ℹ️ Container $CONTAINER_NAME exists but is not running."
else
    echo "❌ Container $CONTAINER_NAME does not exist."
fi
