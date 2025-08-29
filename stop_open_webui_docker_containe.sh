 #!/bin/bash
# Script to stop and remove Open WebUI Docker container

# Container name
CONTAINER_NAME="open-webui"

# Check if the container exists
if docker ps -a --format '{{.Names}}' | grep -q "^${CONTAINER_NAME}\$"; then
    # Stop and remove old container if it exists
    echo "🛑 Stopping container '$CONTAINER_NAME'..."
    if ! docker stop "$CONTAINER_NAME" >/dev/null 2>&1; then
        echo "⚠️ Failed to stop container '$CONTAINER_NAME'. Please check the container status and try again."
        return
    fi

    echo "🗑 Removing container '$CONTAINER_NAME'..."
    if ! docker rm "$CONTAINER_NAME" >/dev/null 2>&1; then
        echo "⚠️ Failed to remove container '$CONTAINER_NAME'. Please check the container status and try again."
        return
    fi

    echo "✅ Container '$CONTAINER_NAME' stopped and removed successfully."
else
    echo "⚠️ Container '$CONTAINER_NAME' does not exist."
fi
