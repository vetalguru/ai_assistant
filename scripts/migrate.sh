#!/usr/bin/env bash
# Moves from the containers of the old start_*.sh scripts to Compose. Run it once.
#
# - stops the old containers "ollama", "open-webui" and "n8n";
# - copies the Open WebUI chats, which lived inside its container, to a volume;
# - saves a copy of the n8n data to backups/, since a new n8n version converts it.
#
# It deletes nothing: the old containers stay, stopped, until you remove them.
set -euo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

OLD_OLLAMA=${OLD_OLLAMA:-ollama}
OLD_OPEN_WEBUI=${OLD_OPEN_WEBUI:-open-webui}
OLD_N8N=${OLD_N8N:-n8n}
OLLAMA_DATA=/root/.ollama
WEBUI_DATA=/app/backend/data
N8N_DATA=/home/node/.n8n

container_exists() {
    docker container inspect "$1" >/dev/null 2>&1
}

# volume_at CONTAINER PATH : the name of the volume mounted there
volume_at() {
    docker container inspect -f \
        "{{range .Mounts}}{{if eq .Destination \"$2\"}}{{.Name}}{{end}}{{end}}" "$1"
}

# check_volume OLD NEW PATH VARIABLE : both containers have to use the same
# volume, otherwise the data would seem lost.
check_volume() {
    local old new
    container_exists "$1" || return 0
    old=$(volume_at "$1" "$3")
    new=$(volume_at "$2" "$3")
    [[ "$old" == "$new" ]] ||
        die "Container '$1' keeps its data in '${old:-no volume}', Compose uses '$new'. Set $4 in .env."
}

# has_file CONTAINER FILE, the container may be stopped
has_file() {
    docker cp "$1:$2" - >/dev/null 2>&1
}

# checksum CONTAINER FILE
checksum() {
    docker cp "$1:$2" - | tar -xO | sha256sum
}

same_file() {
    [[ "$(checksum "$1" "$3")" == "$(checksum "$2" "$3")" ]]
}

[[ -z "$(docker compose ps --status running -q)" ]] ||
    die "The Compose services are running. Stop them first: docker compose down"

echo "Preparing the new containers..."
docker compose create
NEW_OLLAMA=$(docker compose ps -aq ollama)
NEW_OPEN_WEBUI=$(docker compose ps -aq open-webui)
NEW_N8N=$(docker compose ps -aq n8n)

check_volume "$OLD_OLLAMA" "$NEW_OLLAMA" "$OLLAMA_DATA" OLLAMA_VOLUME
check_volume "$OLD_N8N" "$NEW_N8N" "$N8N_DATA" N8N_VOLUME

OLD_CONTAINERS=()
for NAME in "$OLD_OLLAMA" "$OLD_OPEN_WEBUI" "$OLD_N8N"; do
    if container_exists "$NAME"; then
        echo "🛑 Stopping the old container '$NAME'..."
        docker stop "$NAME" >/dev/null
        OLD_CONTAINERS+=("$NAME")
    fi
done

if has_file "$NEW_N8N" "$N8N_DATA/config"; then
    # The copy holds the saved credentials and their key: only for the owner.
    BACKUP="backups/n8n-$(date +%Y%m%d-%H%M%S).tar.gz"
    mkdir -p backups
    (umask 077 && docker cp "$NEW_N8N:$N8N_DATA" - | gzip >"$BACKUP")
    echo "✅ n8n data saved to $BACKUP"
else
    echo "ℹ️ No n8n data yet, nothing to save."
fi

DB="$WEBUI_DATA/webui.db"
if ! container_exists "$OLD_OPEN_WEBUI" || ! has_file "$OLD_OPEN_WEBUI" "$DB"; then
    echo "ℹ️ No old Open WebUI container with chats, nothing to copy."
elif ! has_file "$NEW_OPEN_WEBUI" "$DB"; then
    echo "Copying the Open WebUI chats..."
    docker cp "$OLD_OPEN_WEBUI:$WEBUI_DATA" - |
        docker cp - "$NEW_OPEN_WEBUI:$(dirname "$WEBUI_DATA")"
    # The key that signs sessions and encrypts saved tokens lay outside the data.
    if has_file "$OLD_OPEN_WEBUI" /app/backend/.webui_secret_key; then
        docker cp "$OLD_OPEN_WEBUI:/app/backend/.webui_secret_key" - |
            docker cp - "$NEW_OPEN_WEBUI:$WEBUI_DATA"
    fi
    same_file "$OLD_OPEN_WEBUI" "$NEW_OPEN_WEBUI" "$DB" ||
        die "The copied chats differ from the original, which is intact in '$OLD_OPEN_WEBUI'."
    echo "✅ Chats copied."
elif same_file "$OLD_OPEN_WEBUI" "$NEW_OPEN_WEBUI" "$DB"; then
    echo "ℹ️ The chats are copied already."
else
    VOLUME=$(volume_at "$NEW_OPEN_WEBUI" "$WEBUI_DATA")
    echo "⚠️ The volume '$VOLUME' already holds other chats, so nothing is copied over them."
    echo "   If that is only a copy that broke off, delete it and run this script again:"
    echo "   docker compose down && docker volume rm $VOLUME"
fi

echo
echo "Done. Start the services: docker compose up -d"
if ((${#OLD_CONTAINERS[@]})); then
    echo "When everything is in place, remove the old containers: docker rm ${OLD_CONTAINERS[*]}"
fi
