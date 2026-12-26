# shellcheck shell=bash
# Shared by smoke.sh and migration.sh: a separate copy of the stack with its own
# name, ports and volumes, so that a test never touches the real one.
cd "$(dirname "${BASH_SOURCE[0]}")/.." || exit 1

export COMPOSE_PROJECT_NAME=$PREFIX
export COMPOSE_FILE=compose.yaml:compose.cpu.yaml
export OLLAMA_VOLUME=$PREFIX-ollama OPEN_WEBUI_VOLUME=$PREFIX-open-webui N8N_VOLUME=$PREFIX-n8n
export OLLAMA_PORT=21434 OPEN_WEBUI_PORT=23001 N8N_PORT=25678 BIND_ADDRESS=127.0.0.1
export no_proxy="localhost,127.0.0.1${no_proxy:+,$no_proxy}"

WEBUI=http://127.0.0.1:$OPEN_WEBUI_PORT
N8N=http://127.0.0.1:$N8N_PORT

fail() {
    echo "FAIL: $*" >&2
    docker compose ps -a >&2 || true
    docker compose logs --tail 40 >&2 || true
    exit 1
}

# expect WHAT ACTUAL WANTED
expect() {
    [[ "$2" == "$3" ]] || fail "$1: got '$2', want '$3'"
    echo "ok: $1"
}

wait_for() {
    local _
    for _ in {1..120}; do
        curl -sf -o /dev/null "$1" && return 0
        sleep 1
    done
    fail "$1 does not answer"
}

# api PATH [JSON] : calls Open WebUI as the test user
api() {
    curl -sS "$WEBUI$1" -H "Authorization: Bearer ${TOKEN:-}" \
        -H "Content-Type: application/json" ${2:+-d "$2"}
}

sign_up() {
    TOKEN=$(api /api/v1/auths/signup \
        '{"name":"Test","email":"test@example.com","password":"Test-passw0rd"}' | jq -r .token)
}

sign_in() {
    TOKEN=$(api /api/v1/auths/signin \
        '{"email":"test@example.com","password":"Test-passw0rd"}' | jq -r .token)
}

add_chat() {
    api /api/v1/chats/new \
        '{"chat":{"title":"Keep me","messages":[],"history":{"messages":{},"currentId":null}}}' >/dev/null
}

chats() {
    api /api/v1/chats/ | jq -r '.[].title'
}

# add_workflow CONTAINER
add_workflow() {
    docker cp tests/workflow.json "$1:/tmp/workflow.json" >/dev/null 2>&1
    docker exec "$1" n8n import:workflow --input=/tmp/workflow.json >/dev/null 2>&1
}

workflows() {
    docker compose exec -T n8n n8n list:workflow 2>/dev/null | grep '|' || true
}

# Tests what every start has to give, whatever the data
check_services() {
    wait_for "$WEBUI/health"
    wait_for "$N8N/healthz"
    sign_in
    expect "Open WebUI reaches Ollama" \
        "$(api /ollama/api/version | jq -r .version)" \
        "$(curl -sS "http://127.0.0.1:$OLLAMA_PORT/api/version" | jq -r .version)"
}
