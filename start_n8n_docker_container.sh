#!/usr/bin/env bash
set -e

CONTAINER_NAME="n8n"
VOLUME_NAME="n8n_data"
IMAGE_NAME="docker.n8n.io/n8nio/n8n"
PORT="5678"


if ! docker volume ls --format '{{.Name}}' | grep -q "^${VOLUME_NAME}$"; then
  echo "[INFO] Creating volume ${VOLUME_NAME}..."
  docker volume create ${VOLUME_NAME}
fi

if docker ps --format '{{.Names}}' | grep -q "^${CONTAINER_NAME}$"; then
  echo "[INFO] Container ${CONTAINER_NAME} already started"
  exit 0
fi

echo "[INFO] Running n8n with GPU..."
docker run -d \
  --gpus=all \
  --name ${CONTAINER_NAME} \
  -p ${PORT}:5678 \
  -v ${VOLUME_NAME}:/home/node/.n8n \
  ${IMAGE_NAME}

echo "[INFO] n8n started → http://localhost:${PORT}"
