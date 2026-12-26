#!/usr/bin/env bash
# Starts containers the way the old start_*.sh scripts did, with versions of that
# time, moves them with scripts/migrate.sh and checks that the data has arrived.
set -euo pipefail
PREFIX=ai-assistant-migration
source "$(dirname "${BASH_SOURCE[0]}")/common.sh"
OLD_OPEN_WEBUI_IMAGE=${OLD_OPEN_WEBUI_IMAGE:-ghcr.io/open-webui/open-webui:0.6.26}
OLD_N8N_IMAGE=${OLD_N8N_IMAGE:-docker.n8n.io/n8nio/n8n:1.108.0}
OLLAMA_IMAGE=$(docker compose config --images ollama)

export OLD_OLLAMA=$PREFIX-old-ollama OLD_OPEN_WEBUI=$PREFIX-old-open-webui OLD_N8N=$PREFIX-old-n8n
mkdir -p backups
BACKUPS_BEFORE=$(ls backups)

new_backups() {
    comm -13 <(echo "$BACKUPS_BEFORE") <(ls backups)
}

cleanup() {
    new_backups | while read -r name; do rm -f "backups/$name"; done
    docker compose down -v --timeout 5
    docker rm -f "$OLD_OLLAMA" "$OLD_OPEN_WEBUI" "$OLD_N8N"
    docker volume rm "$OLLAMA_VOLUME" "$OPEN_WEBUI_VOLUME" "$N8N_VOLUME"
}
trap 'cleanup >/dev/null 2>&1 || true' EXIT

echo "Starting the old containers..."
docker run -d -q --name "$OLD_OLLAMA" -p "$OLLAMA_PORT:11434" \
    -v "$OLLAMA_VOLUME:/root/.ollama" "$OLLAMA_IMAGE" >/dev/null
docker run -d -q --name "$OLD_OPEN_WEBUI" -p "$OPEN_WEBUI_PORT:8080" \
    -e OLLAMA_BASE_URL=http://172.17.0.2:11434 "$OLD_OPEN_WEBUI_IMAGE" >/dev/null
docker run -d -q --name "$OLD_N8N" -p "$N8N_PORT:5678" -e N8N_LISTEN_ADDRESS=0.0.0.0 \
    -v "$N8N_VOLUME:/home/node/.n8n" "$OLD_N8N_IMAGE" >/dev/null
wait_for "$WEBUI/health"
wait_for "$N8N/healthz"
sign_up
add_chat
add_workflow "$OLD_N8N"
docker exec "$OLD_OLLAMA" touch /root/.ollama/keep-me

echo "Migrating..."
scripts/migrate.sh || fail "migrate.sh"
BACKUP=$(new_backups)
expect "n8n backup holds the database" \
    "$(tar -tzf "backups/$BACKUP" | grep -c 'database.sqlite$')" 1
expect "n8n backup is for the owner only" "$(stat -c %a "backups/$BACKUP")" 600

docker compose up -d --wait --quiet-pull || fail "the stack does not start on the old data"
check_services
expect "chat arrived" "$(chats)" "Keep me"
expect "workflow arrived" "$(workflows)" "keepme0000000001|Keep me"
docker compose exec -T ollama test -f /root/.ollama/keep-me || fail "the models volume is not the old one"
echo "ok: models volume is the old one"

if scripts/migrate.sh; then fail "migrate.sh runs over running services"; fi
docker compose down --timeout 10 >/dev/null 2>&1
OUTPUT="$(scripts/migrate.sh)" || fail "second migrate.sh"
grep -q "nothing is copied over them" <<<"$OUTPUT" || fail "the second run does not protect the new chats"
docker compose up -d --wait || fail "the stack does not start after a second run"
sign_in
expect "chat still there after a second run" "$(chats)" "Keep me"
expect "old containers are kept" \
    "$(docker ps -aq -f "name=^$PREFIX-old-" | wc -l)" 3
echo "PASS"
