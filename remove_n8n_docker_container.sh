#!/bin/bash

echo "🔍 Checking the n8n container..."

if docker ps -a -q -f name=n8n > /dev/null; then
  echo "🛑 Stopping the n8n container (if running)..."
  docker stop n8n >/dev/null 2>&1

  echo "🗑️ Removing the n8n container..."
  docker rm n8n
  echo "✅ The n8n container has been removed."
else
  echo "⚠️ The n8n container does not exist."
fi
