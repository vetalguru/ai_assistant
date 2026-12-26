#!/usr/bin/env bats
# Tests the scripts without Docker or a GPU: the commands they call are replaced.
# shellcheck disable=SC2016 # the replaced commands expand their variables themselves

setup() {
    ROOT=$(cd "$BATS_TEST_DIRNAME/.." && pwd)
    BIN=$BATS_TEST_TMPDIR/bin
    LOG=$BATS_TEST_TMPDIR/log
    mkdir -p "$BIN"
    export LOG PATH="$BIN:$PATH"
    fake docker '
        case "$*" in
            "compose ps --status running -q ollama") echo "${OLLAMA_ID-abc}" ;;
            *"ollama list") printf "NAME ID SIZE\nfirst:1b x 1 GB\nsecond:2b y 2 GB\n" ;;
            "compose port ollama 11434") echo 127.0.0.1:9999 ;;
            *) echo "$*" >>"$LOG"; echo "${ANSWER-Hi}" ;;
        esac'
}

# fake NAME BODY : puts a replacement of a command in front of the real one
fake() {
    printf '#!/usr/bin/env bash\n%s\n' "$2" >"$BIN/$1"
    chmod +x "$BIN/$1"
}

@test "download: every name in the menu is a clean model name" {
    for number in 1 2 3 4 5; do
        run "$ROOT/scripts/download_model.sh" <<<"$number"
        [ "$status" -eq 0 ]
    done
    run cat "$LOG"
    [ "${#lines[@]}" -eq 5 ]
    [ "${lines[2]}" = "compose exec -T ollama ollama pull phi4" ]
    for line in "${lines[@]}"; do
        [[ "${line##* }" =~ ^[a-z0-9-]+(:[a-z0-9]+)?$ ]]
    done
}

@test "download: takes any model as an argument" {
    run "$ROOT/scripts/download_model.sh" smollm2:135m
    [ "$status" -eq 0 ]
    grep -qx "compose exec -T ollama ollama pull smollm2:135m" "$LOG"
}

@test "menu: wrong answers are asked again" {
    run "$ROOT/scripts/run_model.sh" <<<$'0\nabc\n3\n08\n\n2'
    [ "$status" -eq 0 ]
    grep -qx "compose exec -T ollama ollama run second:2b" "$LOG"
}

@test "menu: no answer is an error" {
    run "$ROOT/scripts/run_model.sh" </dev/null
    [ "$status" -eq 1 ]
    [ ! -e "$LOG" ]
}

@test "every model script stops when Ollama is not running" {
    export OLLAMA_ID=""
    for script in download_model run_model test_model_docker test_model_http_api; do
        run "$ROOT/scripts/$script.sh" some-model
        [ "$status" -eq 1 ]
        [[ "$output" == *"docker compose up -d"* ]]
    done
    [ ! -e "$LOG" ]
}

@test "test in the container: an empty answer is a failure" {
    ANSWER="" run "$ROOT/scripts/test_model_docker.sh" first:1b
    [ "$status" -eq 1 ]
    run "$ROOT/scripts/test_model_docker.sh" first:1b
    [ "$status" -eq 0 ]
}

@test "test over HTTP: quotes in the answer survive, errors are shown" {
    fake curl 'echo "${!#}" >>"$LOG"; echo "$REPLY_JSON"'
    REPLY_JSON='{"response":"I say \"yes\""}' run "$ROOT/scripts/test_model_http_api.sh" first:1b
    [ "$status" -eq 0 ]
    [[ "$output" == *'I say "yes"'* ]]
    grep -qx "http://127.0.0.1:9999/api/generate" "$LOG"

    REPLY_JSON='{"error":"model not found"}' run "$ROOT/scripts/test_model_http_api.sh" first:1b
    [ "$status" -eq 1 ]
    [[ "$output" == *"model not found"* ]]

    REPLY_JSON='{"response":"","thinking":"Hmm"}' run "$ROOT/scripts/test_model_http_api.sh" first:1b
    [ "$status" -eq 0 ]

    REPLY_JSON='{"response":""}' run "$ROOT/scripts/test_model_http_api.sh" first:1b
    [ "$status" -eq 1 ]
}

@test "gpu: bars match the load, missing values do not stop it" {
    fake nvidia-smi 'printf "0, Big GPU, 100, 0, 16384, 60, 200.51, 2100, 7000\n1, Small GPU, [N/A], 4096, 8192, 40, [N/A], 300, 400\n"'
    fake intel_gpu_top 'exit 1'
    run "$ROOT/scripts/gpu_status.sh" --once
    [ "$status" -eq 0 ]
    full=$(printf '█%.0s' {1..30})
    empty=$(printf '░%.0s' {1..30})
    half=$(printf '█%.0s' {1..15})$(printf '░%.0s' {1..15})
    [[ "$output" == *"GPU usage"*"[$full]"*"100%"* ]]
    [[ "$output" == *"Memory usage"*"[$empty]"*"0/16384 MiB"* ]]
    [[ "$output" == *"GPU usage"*"[$empty]"*"?%"* ]]
    [[ "$output" == *"Memory usage"*"[$half]"*"4096/8192 MiB"* ]]
}

@test "gpu: a failing nvidia-smi is reported" {
    fake nvidia-smi 'echo "Driver not loaded"; exit 9'
    run "$ROOT/scripts/gpu_status.sh" --once
    [ "$status" -eq 0 ]
    [[ "$output" == *"nvidia-smi failed: Driver not loaded"* ]]
}

@test "gpu: Intel shows the last complete sample of a cut-off output" {
    fake intel_gpu_top 'cat <<"JSON"
[
{
	"frequency": { "requested": 0.0, "actual": 350.0, "unit": "MHz" },
	"engines": {
		"Render/3D": { "busy": 5.5, "unit": "%" }
	}
},
{
	"frequency": { "requested": 0.0, "actual": 1149.6, "unit": "MHz" },
	"engines": {
		"Render/3D": { "busy": 90.7, "unit": "%" },
		"Video": { "busy": 0.0, "unit": "%" }
	}
},
{
	"frequency": { "requested"
JSON'
    run "$ROOT/scripts/gpu_status.sh" --once
    [ "$status" -eq 0 ]
    [[ "$output" == *"Render/3D"*" 90%"* ]]
    [[ "$output" == *"Video "*" 0%"* ]]
    [[ "$output" == *"1150 MHz"* ]]
}
