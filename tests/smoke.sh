#!/usr/bin/env bash
# Starts the stack on the CPU, fills it, makes the containers anew and checks
# that the data is still there. MODEL="" skips the download of a small model.
set -euo pipefail
PREFIX=ai-assistant-smoke
source "$(dirname "${BASH_SOURCE[0]}")/common.sh"
MODEL=${MODEL-smollm2:135m}

trap 'docker compose down -v --timeout 5 >/dev/null 2>&1' EXIT

docker compose up -d --wait --quiet-pull || fail "the stack does not start"
sign_up
check_services

for SERVICE in "ollama 11434" "open-webui 8080" "n8n 5678"; do
    # shellcheck disable=SC2086 # name and port are two arguments
    ADDRESS=$(docker compose port $SERVICE)
    expect "${SERVICE% *} is open to this computer only" "${ADDRESS%:*}" 127.0.0.1
done

add_chat
add_workflow "$(docker compose ps -q n8n)"
if [[ -n "$MODEL" ]]; then
    scripts/download_model.sh "$MODEL" >/dev/null 2>&1 || fail "download_model.sh"
fi

echo "Making the containers anew..."
docker compose down --timeout 10 >/dev/null 2>&1
docker compose up -d --wait || fail "the stack does not start again"

expect "still logged in to Open WebUI" "$(api /api/v1/auths/ | jq -r .email)" test@example.com
expect "chat kept" "$(chats)" "Keep me"
expect "workflow kept" "$(workflows)" "keepme0000000001|Keep me"
check_services

if [[ -n "$MODEL" ]]; then
    expect "model kept" "$(docker compose exec -T ollama ollama list | awk 'NR > 1 { print $1 }')" "$MODEL"
    expect "Open WebUI sees the model" "$(api /ollama/api/tags | jq -r '.models[].name')" "$MODEL"
    # One model, so the menu has one answer.
    scripts/test_model_docker.sh <<<1 || fail "test_model_docker.sh"
    scripts/test_model_http_api.sh <<<1 || fail "test_model_http_api.sh"
    if scripts/test_model_http_api.sh no-such-model; then fail "a missing model passes the test"; fi
fi
echo "PASS"
