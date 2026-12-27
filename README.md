# ai_assistant

[![CI](https://github.com/vetalguru/ai_assistant/actions/workflows/ci.yml/badge.svg)](https://github.com/vetalguru/ai_assistant/actions/workflows/ci.yml)

A local AI on your own computer, started with one command:

| Service | What it does | Address |
| --- | --- | --- |
| [Ollama](https://ollama.com) | runs language models on the NVIDIA GPU | http://localhost:11434 |
| [Open WebUI](https://openwebui.com) | a chat with these models in the browser | http://localhost:3001 |
| [n8n](https://n8n.io) | automation that can use the models too | http://localhost:5678 |

## Start

You need Docker with Compose 2.24.4 or newer. For the GPU you also need the
NVIDIA driver and the
[NVIDIA Container Toolkit](https://docs.nvidia.com/datacenter/cloud-native/container-toolkit/latest/install-guide.html),
or Docker Desktop on Windows, which includes it.

**Used the old `start_*.sh` scripts before? Do [the move](#moving-from-the-old-scripts) first.**

```bash
git clone https://github.com/vetalguru/ai_assistant.git
cd ai_assistant
docker compose up -d
scripts/download_model.sh
```

Then open http://localhost:3001. The first account you create there is the
administrator.

Without an NVIDIA GPU, models run on the CPU, only slower. Create a `.env` file with
this line before you start:

```bash
COMPOSE_FILE=compose.yaml:compose.cpu.yaml
```

The error `could not select device driver "nvidia"` means that Docker does not see the
GPU: install the NVIDIA Container Toolkit, or use the CPU as above.

## Everyday commands

| Command | What it does |
| --- | --- |
| `docker compose up -d` | start, or apply changed settings |
| `docker compose down` | stop, all data stays |
| `docker compose ps` | show what is running |
| `docker compose logs -f open-webui` | show the log of a service |
| `scripts/download_model.sh [MODEL]` | download a model |
| `scripts/run_model.sh [MODEL]` | chat with a model in the terminal |
| `scripts/test_model_docker.sh [MODEL]` | check that a model answers |
| `scripts/test_model_http_api.sh [MODEL]` | the same through the HTTP API, needs `curl` and `jq` |
| `scripts/gpu_status.sh` | live load of NVIDIA and Intel GPUs |

Without `MODEL` the scripts show a menu. The services start again by themselves after a
reboot, until you stop them.

## Ollama in n8n

In the Ollama credential of n8n, set the base URL to `http://ollama:11434`. Inside
the containers `localhost` is the container itself, and the IP addresses change.

## Data

Everything lives in three Docker volumes and survives updates and `docker compose down`:

| Volume | What is in it |
| --- | --- |
| `ollama` | downloaded models |
| `open-webui` | accounts, chats, settings |
| `n8n_data` | workflows, credentials and the key that encrypts them |

> **Warning:** `docker compose down -v` deletes these volumes with all your data.
> Leave out the `-v`.

To save a copy of the chats and workflows:

```bash
COPY=backups/$(date +%F) && mkdir -p "$COPY"
docker compose stop
docker compose cp open-webui:/app/backend/data "$COPY/open-webui"
docker compose cp n8n:/home/node/.n8n "$COPY/n8n"
docker compose start
```

The copy holds passwords and keys in a readable form, keep it private.

## Settings

Copy `.env.example` to `.env` and change what you need: ports, volumes, versions, the
time zone of n8n.

**Network.** All three services are open to this computer only. To open the chat and n8n
to your network, set `BIND_ADDRESS=0.0.0.0`. Create your accounts first, because the
first visitor becomes the administrator. n8n also needs `N8N_SECURE_COOKIE=false`,
because it does not allow a login over plain http from another computer. Ollama has no
login at all, so it always stays on this computer.

**Versions.** The versions are fixed in `compose.yaml`, so an update happens only when you
want it. Make a copy of the data, change the version there or in `.env`, and run
`docker compose up -d`. Going back to an older version may not work, because new versions
convert the data.

## Moving from the old scripts

Earlier this repository had a script for each container. Your models and workflows are in
the volumes `ollama` and `n8n_data`, and Compose uses the same ones. The Open WebUI
chats were only inside its container, and **removing that container deletes them**. So do not
remove the old containers, run this once instead:

```bash
scripts/migrate.sh
docker compose up -d
```

The script stops the old containers, copies the chats to the new volume and saves a copy of
the n8n data to `backups/`. It deletes nothing. When everything is in place, remove the old
containers with the command that the script prints.

Good to know:

- Compose warns that a volume "already exists but was not created by Docker Compose".
  That is expected: it is your old volume.
- Open WebUI asks you to log in once more.
- If Open WebUI shows no models, it remembers the old address of Ollama. In
  **Admin Panel → Settings → Connections** set it to `http://ollama:11434`.
- Change the address in the Ollama credential of n8n as well.
- n8n moves from version 1 to 3. Open your workflows and check that they still run.
- The services were open to the whole network before, now only to this computer. See
  [Settings](#settings) to change that.

## Tests

```bash
bats tests/scripts.bats   # the scripts, without Docker
tests/smoke.sh            # the whole stack on the CPU, with a small model
tests/migration.sh        # the move from the old scripts
```

The last two use their own containers, volumes and ports, and clean up after themselves.
CI runs all of them on every change. It has no GPU, so the GPU part is checked only by
hand.

## License

[MIT](LICENSE) for the files in this repository. Ollama, Open WebUI, n8n and the models
have licenses of their own.
