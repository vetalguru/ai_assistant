# shellcheck shell=bash
# Shared helpers, sourced by the other scripts.

# Compose reads compose.yaml and .env from the current directory.
cd "$(dirname "${BASH_SOURCE[0]}")/.." || exit 1

die() {
    echo "❌ $*" >&2
    exit 1
}

require_ollama() {
    [[ -n "$(docker compose ps --status running -q ollama)" ]] ||
        die "Ollama is not running. Start it first: docker compose up -d"
}

# Runs a command in the Ollama container, with a terminal when there is one.
in_ollama() {
    if [[ -t 0 && -t 1 ]]; then
        docker compose exec ollama "$@"
    else
        docker compose exec -T ollama "$@"
    fi
}

# Prints the downloaded models, one name per line.
list_models() {
    docker compose exec -T ollama ollama list </dev/null | awk 'NR > 1 { print $1 }'
}

# choose_model MODEL... : asks for one of the models and prints its name.
# The menu goes to stderr, so the answer can be captured.
choose_model() {
    local models=("$@") choice i
    for i in "${!models[@]}"; do
        printf '%d) %s\n' "$((i + 1))" "${models[i]}" >&2
    done
    while read -rp "Enter number [1-${#models[@]}]: " choice; do
        if [[ "$choice" =~ ^[1-9][0-9]{0,3}$ ]] && ((choice <= ${#models[@]})); then
            echo "${models[choice - 1]}"
            return 0
        fi
        echo "Please enter a number from 1 to ${#models[@]}." >&2
    done
    return 1
}

# choose_downloaded_model [MODEL] : the given model, or a menu of downloaded ones.
choose_downloaded_model() {
    local list models
    if [[ -n "${1:-}" ]]; then
        echo "$1"
        return 0
    fi
    list=$(list_models) || die "Could not read the list of models."
    [[ -n "$list" ]] || die "No models yet. Download one: scripts/download_model.sh"
    mapfile -t models <<<"$list"
    choose_model "${models[@]}" || die "No model selected."
}
