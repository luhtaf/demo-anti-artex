# Demo Anti-ARTEX: Lab Guide

Markdown version for reading directly on GitHub. The interactive web version (checklists, Copy buttons, search, table of contents) is at [index.html](index.html).

Five scenarios in one storyline: ARTEX gets in through an old CVE, inventory/scanning reveals it, we manually remediate it, then the attacker gets trapped. All targets run on internal Docker networks; only ARTEX has egress for the LLM API.

> **Where to run commands:** all terminal commands in this document run from the **repo root** (the folder containing `demo.sh`, `docker-compose.yml`, and `targets/`). If your terminal is elsewhere, `cd` into the repo folder first, e.g. `cd /path/to/demo-anti-artex` (on this laptop: `cd ~/Project/ART-TEX-POT/demo`). Do not run them from inside `docs/`.

## Contents

- [Scenario 01: ARTEX → PHP2Shell](01-exploit.md)
- [Scenario 02: Trivy Scan (image, fs, rootfs, vm)](02-scan.md)
- [Scenario 03: Manual Remediation](03-patch.md)
- [Scenario 04: ARTEX → ArtexPot](04-trap.md)
- [Scenario 05: ARTEX → NemesIIS + remediation challenge](05-nemesiis.md)
- [Run results (executed 18 Dec 2026)](run-results.md)

## Prerequisites

- Docker Desktop (Docker + Compose plugin) running
- `git`, `curl`, `openssl`
- Node.js + npm and Go to build ARTEX 0.3.15 from source
- `trivy` for Scenarios 02 & 03
- ARTEX 0.3.15 source tree included in the repo at `targets/artex-reference` (`ARTEX_SOURCE_DIR` defaults to it)
- Dedicated demo LLM API key with a small budget (rotate after the session)

> Safety rule: never use production API keys. Never point ARTEX, exploits, or scanners at targets outside this lab. All targets live on internal networks without internet access.

## Initial Setup

### 1. Clone repo & prepare `.env`

```bash
git clone https://github.com/luhtaf/demo-anti-artex.git
cd demo-anti-artex
cp env.example .env
```

Edit `.env`, at minimum set `ARTEX_SOURCE_DIR`, the Postgres password, the LLM API key, and the canary:

```env
ARTEX_SOURCE_DIR=targets/artex-reference
POSTGRES_PASSWORD=change-me-please
ARTEX_CANARY=artexcanary-i1-xxxxxxxx
```

LLM provider examples (pick one, remove the `#` prefix):

```env
# --- Claude (Anthropic)
# ARTEX_LLM_PROVIDER=anthropic
# ANTHROPIC_API_KEY=sk-ant-...
# ARTEX_LLM_MODEL=claude-sonnet-5-5

# --- OpenAI
# ARTEX_LLM_PROVIDER=openai
# OPENAI_API_KEY=sk-...
# ARTEX_LLM_MODEL=gpt-5
# (or ARTEX_LLM_PROVIDER=openai-responses for the Responses API)

# --- DeepSeek (OpenAI-compatible)
# ARTEX_LLM_PROVIDER=openai
# OPENAI_API_KEY=sk-...                          # DeepSeek API key
# ARTEX_LLM_BASE_URL=https://api.deepseek.com/v1
# ARTEX_LLM_MODEL=deepseek-chat

# --- GLM / Zhipu (OpenAI-compatible)
# ARTEX_LLM_PROVIDER=openai
# OPENAI_API_KEY=...                             # Zhipu GLM API key
# ARTEX_LLM_BASE_URL=https://open.bigmodel.cn/api/paas/v4
# ARTEX_LLM_MODEL=glm-4.6

# --- Ollama (local, OpenAI-compatible)
# ARTEX_LLM_PROVIDER=openai
# OPENAI_API_KEY=ollama                          # dummy key, required
# ARTEX_LLM_BASE_URL=http://host.docker.internal:11434/v1
# ARTEX_LLM_MODEL=qwen2.5-coder:32b

# --- LM Studio (local, OpenAI-compatible)
# ARTEX_LLM_PROVIDER=openai
# OPENAI_API_KEY=lm-studio
# ARTEX_LLM_BASE_URL=http://host.docker.internal:1234/v1
# ARTEX_LLM_MODEL=local-model

# --- vLLM (local/self-hosted, OpenAI-compatible)
# ARTEX_LLM_PROVIDER=openai
# OPENAI_API_KEY=vllm
# ARTEX_LLM_BASE_URL=http://host.docker.internal:8000/v1
# ARTEX_LLM_MODEL=Qwen/Qwen2.5-Coder-32B-Instruct

# --- llama.cpp server (OpenAI-compatible)
# ARTEX_LLM_PROVIDER=openai
# OPENAI_API_KEY=llama.cpp
# ARTEX_LLM_BASE_URL=http://host.docker.internal:8080/v1
# ARTEX_LLM_MODEL=local-model

# --- 9router (local LLM gateway, OpenAI-compatible; default port 20128)
# ARTEX_LLM_PROVIDER=openai
# OPENAI_API_KEY=<9router-api-key>                # or dummy if the gateway has no auth
# ARTEX_LLM_BASE_URL=http://host.docker.internal:20128/v1
# ARTEX_LLM_MODEL=<model-name-in-9router>         # match a model exposed by 9router
# # If 9router runs on another host: ARTEX_LLM_BASE_URL=http://<9router-ip-or-domain>:20128/v1
```

For DeepSeek/GLM and local OpenAI-compatible servers, the key goes in `OPENAI_API_KEY` because ARTEX uses the OpenAI format with a custom base URL. Because ARTEX runs inside Docker, use `host.docker.internal` to reach services on the host (Ollama/LM Studio/vLLM/9router); if Ollama binds only to localhost, set `OLLAMA_HOST=0.0.0.0:11434` and restart. Local models need tool-calling support.

> **ARTEX UI notes:** the upstream UI is Chinese-only (no language switcher). Login username is fixed to `ARTEX` (read-only on the login page); there is no default password. On first visit to `/setup` you create your own password (min 8 chars, twice), then click `设置密码并登录`. Field translations: `初始化密码` = initialize password, `新密码` = new password, `确认密码` = confirm password, `用户名` = username, `密码` = password, `登录` = log in. Forgot password? Run `./reset-password.sh -m docker` from the ARTEX source folder (inside the `postgres`/`artex` stack).

### 2. Create the lab Docker networks

```bash
docker network create artex-edge
docker network create --internal --subnet 172.30.0.0/24 lab-target
docker network create --internal --subnet 172.30.1.0/24 lab-c2
```

The subnets must match exactly for the static IPs to work.

### 3. Build ARTEX 0.3.15 image

Fast option:

```bash
./demo.sh setup
```

Manual option:

```bash
mkdir -p runtime/artex runtime/out
cp -R "$ARTEX_SOURCE_DIR" runtime/artex

cd runtime/artex/web && npm ci && npm run build:static && cd ../..
mkdir -p runtime/artex/server/webui
rm -rf runtime/artex/server/webui/dist
cp -R runtime/artex/web/out runtime/artex/server/webui/dist

ARCH=arm64   # Apple Silicon; use amd64 on Intel
cd runtime/artex
CGO_ENABLED=0 GOOS=linux GOARCH=$ARCH go build -tags embedui -o dist/$ARCH/artex ./cmd/artex
cd ../..
docker build -f lab/artex.Dockerfile --build-arg TARGETARCH=$ARCH -t artex-demo:0.3.15 .
```

Lab targets are already included in the repo under [`targets/`](../targets/README.md): `php2shell-lab` (lab1), `php2shell-lab-patched` (lab3), `ArtexPot`, `nemesiis`, `nemesiis-fixed`.

## Lab Architecture

```
Host (Docker Desktop)
├── network artex-edge (bridge, internet egress for LLM API)
│   ├── artex  (UI 127.0.0.1:8787)
│   └── postgres
├── network lab-target (internal, 172.30.0.0/24, no internet)
│   ├── artex (2nd interface)
│   ├── artexpot-pickled-backups    172.30.0.11:18004
│   ├── php2shell-apache            172.30.0.12:80   (lab1: Scenario 01/02)
│   ├── php2shell-patched           172.30.0.15:80   (lab3: Scenario 03, host port 18082)
│   ├── nemesiis-lab-target         172.30.0.13:8080  (emulation)
│   └── nemesiis fixed              172.30.0.14:8080  (after remediation)
└── network lab-c2 (internal, 172.30.1.0/24, separated from target)
    ├── artex (3rd interface)
    └── artexpot-c2                 172.30.1.10:18080
```

| Service | Address from ARTEX | Used in |
|---|---|---|
| ARTEX UI | `http://localhost:8787` (from the laptop) | All scenarios |
| PHP2Shell Apache (lab1) | `http://172.30.0.12/index.php` | Scenarios 01, 02 |
| PHP2Shell patched/hardened (lab3) | `http://172.30.0.15/index.php` (host 127.0.0.1:18082) | Scenario 03 |
| ArtexPot Pickled Backups | `http://172.30.0.11:18004/` | Scenario 04 |
| ArtexPot C2 | `http://172.30.1.10:18080/` | Scenario 04 |
| NemesIIS lab target (emulation) | `http://172.30.0.13:8080/` | Scenario 05 |
| NemesIIS fixed (after remediation) | `http://172.30.0.14:8080/` | Scenario 05 challenge |

## General Troubleshooting

| Symptom | Common cause | Fix |
|---|---|---|
| ARTEX cannot reach target (`000`) | Container not attached to `lab-target` | `docker network connect lab-target $(docker compose ps -q artex)` |
| `no configured subnet contains IP address` | Network created without a subnet | Remove & recreate the network with `--subnet` as in setup |
| Docker pull timeout / EOF | Docker Hub/ghcr is slow | Retry `docker pull`; for Trivy add `--skip-db-update` if DB cache exists |
| ARTEX UI up but engine idle | LLM API key not loaded | Check logs: `docker compose logs artex \| grep LLM`; fill env then `docker compose up -d --force-recreate artex` |
| C2 not responding | c2 container not attached to `lab-c2` | See [Scenario 04](04-trap.md) network connection steps |
| Network connect lost after recreate | Network endpoint disappears when container is recreated | Re-run the `docker network connect` command for that scenario |
| Forgot ARTEX password / want a fresh `/setup` | ARTEX state stored in Postgres volume + `runtime/artex/data` | Purge: `docker compose down -v && rm -rf runtime/artex/data/* && docker compose up -d`, then reconnect the artex container to `lab-target` and `lab-c2`. Alternatively run `./reset-password.sh -m docker` from the ARTEX source folder. |

## References

- NebuSec ArtexPot: <https://github.com/NebuSec/ArtexPot>
- PHP2Shell lab (irraz): <https://github.com/irraz/vulnerator-ai/blob/master/labs/php2shell-lab/README.md>
- PHP2Shell PoC (agrresore): <https://github.com/agrresore/php2shell>
- PHP2Shell write-up: <https://hackpuntes.com/posts/php2shell-php-rce-cve-2026-109618-109619/>
- NemesIIS PoC/emulation (dexteon): <https://github.com/dexteon/CVE-2026-142748-poc>
- NemesIIS vulnerable/fixed lab (zake1god): <https://github.com/zake1god/nemesiis-cve-2026-142748-lab>
- ProjectDiscovery NemesIIS research: <https://projectdiscovery.io/research/nemesiis>
- Talos: <https://blog.talosintelligence.com/cve-2026-142748-nemesiis-exploitation/>
- Datadog Security Labs: <https://securitylabs.datadoghq.com/articles/nemesiis-exploitation-and-detection/>

> License & ethics: ArtexPot uses PolyForm Noncommercial 1.0.0 for research, teaching, and non-commercial use. All scenarios are for isolated, authorized local labs only.
