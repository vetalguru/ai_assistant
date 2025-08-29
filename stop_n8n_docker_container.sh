#!/bin/bash

echo "🔍 Checking the container n8n..."

if docker ps -q -f name=n8n > /dev/null; then
  echo "🛑 Stopping the container n8n..."
  docker stop n8n
  echo "✅ The container n8n stopped."
else
  echo "⚠️ The container n8n is not running."
fi
