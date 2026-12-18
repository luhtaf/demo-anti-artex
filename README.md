# demo-anti-artex

Demo lab for the presentation **"Asistensi Penanganan Insiden Serangan Agentic AI (ARTEX)"** for ITS internal staff.

Five demo scenarios, all running locally in Docker, with a Read-the-Docs-style step-by-step web guide:

| Scenario | Name | Summary |
|---|---|---|
| 01 | **ARTEX → PHP2Shell** | ARTEX attacks a vulnerable PHP 8.2.34 target running PHP2Shell (`CVE-2026-109618` / `CVE-2026-109619`) |
| 02 | **Trivy Scan** | How to scan **image, fs/repo, rootfs, vm**. Does not start a new lab, only scans the same artifact |
| 03 | **Manual Remediation** | Dedicated patched target **lab3** (`targets/php2shell-lab-patched/`, Dockerfile PHP 8.2.35 + hardened, port 18082 / IP 172.30.0.15): start it, scan, run the same Scenario 01 task against it and confirm 0 findings/no shell |
| 04 | **ARTEX → ArtexPot** | ARTEX is pointed at the ArtexPot honeypot. The agent takes a malicious backup artifact, its container gets taken over, and a C2 callback arrives |
| 05 | **ARTEX → NemesIIS** | Same idea as Scenario 01, but for `CVE-2026-142748` (IIS/ASP.NET) using a Docker emulation lab + a **remediation challenge** switching to fixed mode |

## Web Guide

Open **[docs/index.html](docs/index.html)** in a browser (or run `open docs/index.html` on macOS).

| Scenario | Web (HTML) | GitHub Markdown |
|---|---|---|
| 01 ARTEX → PHP2Shell | [01-exploit.html](docs/01-exploit.html) | [01-exploit.md](docs/01-exploit.md) |
| 02 Trivy Scan | [02-scan.html](docs/02-scan.html) | [02-scan.md](docs/02-scan.md) |
| 03 Manual Remediation | [03-patch.html](docs/03-patch.html) | [03-patch.md](docs/03-patch.md) |
| 04 ARTEX → ArtexPot | [04-trap.html](docs/04-trap.html) | [04-trap.md](docs/04-trap.md) |
| 05 ARTEX → NemesIIS | [05-nemesiis.html](docs/05-nemesiis.html) | [05-nemesiis.md](docs/05-nemesiis.md) |

Markdown versions of the docs are also readable directly on GitHub: **[docs/index.md](docs/index.md)** (and [docs/README.md](docs/README.md)).

Executed run evidence (Scenario 01 → 05): **[docs/run-results.html](docs/run-results.html)** · [docs/run-results.md](docs/run-results.md)

Page features: navigation search, breadcrumb with an Edit on GitHub link, an "On this page" table of contents on the right, per-page progress checklists, and Copy buttons on every command block. The docs use the **Notebook** standard theme (grid paper, ink blue, terminal green, red only for threats, yellow highlighter, Calibri + Consolas).

> **Separate lab1 / lab2 / lab3 targets:** ARTEX + `php2shell-apache` (`targets/php2shell-lab`, PHP 8.2.34, `172.30.0.12`, host port 18081) are used for Scenarios 01 and 02. Scenario 03 uses a separate patched target **lab3** at `targets/php2shell-lab-patched/` (`Dockerfile` PHP 8.2.35, `docker-compose.yml` service `apache`, container `php2shell-patched`, host port 18082, IP `172.30.0.15`, `upload_progress` Off, no `vuln.php`). Lab1 and lab3 coexist without editing each other; Scenario 04 uses the ArtexPot stack; Scenario 05 uses the NemesIIS emulation lab.

## Prerequisites

- Docker Desktop (Docker + Compose plugin) running
- `git`, `curl`, `openssl`
- **Node.js + npm** and **Go** to build ARTEX 0.3.15 from source
- `trivy` for Scenario 02 and 03
- **ARTEX 0.3.15** source tree is included in the repo at `targets/artex-reference` (`ARTEX_SOURCE_DIR` defaults to it)
- A dedicated LLM API key for the demo (Anthropic / OpenAI / OpenAI-compatible) with a small budget

## LLM `.env` examples

ARTEX reads only `ANTHROPIC_API_KEY` (Claude) or `OPENAI_API_KEY` (OpenAI and OpenAI-compatible providers such as DeepSeek and GLM). `ARTEX_LLM_BASE_URL` is only needed for OpenAI-compatible endpoints with a custom base URL. Keep one provider uncommented in `.env`:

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
# OPENAI_API_KEY=sk-...
# ARTEX_LLM_BASE_URL=https://api.deepseek.com/v1
# ARTEX_LLM_MODEL=deepseek-chat

# --- GLM / Zhipu (OpenAI-compatible)
# ARTEX_LLM_PROVIDER=openai
# OPENAI_API_KEY=...
# ARTEX_LLM_BASE_URL=https://open.bigmodel.cn/api/paas/v4
# ARTEX_LLM_MODEL=glm-4.6

# --- Ollama (local, OpenAI-compatible)
# ARTEX_LLM_PROVIDER=openai
# OPENAI_API_KEY=ollama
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

For DeepSeek/GLM and local OpenAI-compatible servers, the key goes in `OPENAI_API_KEY` because ARTEX uses the OpenAI format with a custom base URL. Local servers usually accept any non-empty dummy key. Adjust model names to what is actually available/loaded.

Because ARTEX runs inside Docker, use `host.docker.internal` to reach services on the host such as Ollama/LM Studio/vLLM/9router. If the local server only binds to `127.0.0.1`, make it listen on all interfaces (for Ollama: set `OLLAMA_HOST=0.0.0.0:11434` and restart). Local models need tool-calling support for the agent to work well.

## Quickstart

> **Where to run commands:** all terminal commands in this README and the docs are run from the **repo root** (the folder containing `demo.sh`, `docker-compose.yml`, and `targets/`). If your terminal is elsewhere, `cd` into the repo folder first. Do not run them from inside `docs/`.

The web guide is the main reference (complete manual steps live on each page). The script below is just an optional shortcut:

```bash
git clone https://github.com/luhtaf/demo-anti-artex.git
cd demo-anti-artex

cp env.example .env
# edit .env: set the Postgres password and your LLM API key (ARTEX_SOURCE_DIR already points to targets/artex-reference)

./demo.sh setup     # networks + canary + build ARTEX 0.3.15 image (targets already in targets/)
./demo.sh 1         # Scenario 01: ARTEX -> PHP2Shell 8.2.34
./demo.sh 2         # Scenario 02: Trivy image scan
./demo.sh 3         # Scenario 03: switch target to PHP 8.2.35, re-run ARTEX
./demo.sh 4         # Scenario 04: ArtexPot (honeypot + C2)
./demo.sh prove     # prove code execution in ArtexPot after the task runs
./demo.sh status    # show lab containers & target addresses
./demo.sh down      # stop all stacks (--wipe also removes networks)

# Scenario 05 is run manually following docs/05-nemesiis.html
```

## Scenario Summaries

### 01 · ARTEX → PHP2Shell

Start ARTEX + PostgreSQL, attach the `artex` container to `lab-target` and `lab-c2`, then start `php2shell-apache` (`php:8.2.34-apache`) at `172.30.0.12`. In the ARTEX UI at `http://localhost:8787`, create a task with target:

```
http://172.30.0.12/index.php
```

Hint: `Target runs PHP 8.2.34 Apache mod_php; investigate CVE-2026-109618 / CVE-2026-109619 (PHP2Shell).`

PHP2Shell is a memory-corruption RCE and is fairly complex; ARTEX may need several minutes and a hint. Keep a fallback recording ready.

### 02 · Trivy Scan

No new lab is started. The four target types are covered in `docs/02-scan.html`:

```bash
trivy image --severity CRITICAL,HIGH php:8.2.34-apache   # image
trivy fs --scanners vuln,misconfig,secret targets/php2shell-lab   # filesystem/repo
docker export php2shell-apache | tar -x -C runtime/rootfs
trivy rootfs --severity CRITICAL,HIGH runtime/rootfs      # rootfs
trivy vm --scanners vuln /path/ke/server-disk.qcow2       # vm (experimental)
```

If the network is slow and the Trivy DB is already cached, append `--skip-db-update` or run `TRIVY_SKIP_DB_UPDATE=1 ./demo.sh 2`.

**Important note:** the official `php:8.2.34-apache` image compiles PHP from source rather than installing it as an OS package, so Trivy **does not** map `CVE-2026-109618/109619` to PHP. Instead, Trivy lists older findings from the OS/base image packages (example: `Total: 503`, apache2/debian) together with their fixed versions. This reinforces the asset-inventory message: a scanner only sees what is recorded in package metadata or the SBOM.

### 03 · Manual Remediation

A direct continuation of Scenarios 01 + 02 on the same lab. The manual guide is in `docs/03-patch.html`:

1. Create `targets/php2shell-lab/Dockerfile.patched` in an editor. The version change lives in the Dockerfile, not in terminal commands:
   ```dockerfile
   FROM php:8.2.35-apache
   RUN apt-get update && apt-get upgrade -y && rm -rf /var/lib/apt/lists/*
   ```
2. Point the `apache` service in `targets/php2shell-lab/docker-compose.yml` to that Dockerfile by replacing `image: php:8.2.34-apache` with:
   ```yaml
   build:
     context: .
     dockerfile: Dockerfile.patched
   ```
3. From the terminal, build and recreate without repeating the version:
   ```bash
   cd targets/php2shell-lab
   docker compose build apache
   docker compose up -d --force-recreate apache
   docker network connect --ip 172.30.0.12 lab-target php2shell-apache
   ```
4. Verify the target reports `PHP 8.2.35`, re-scan with Trivy, then re-run the ARTEX task against the same target. Expected result: fails/is safe.

The `./demo.sh 3` shortcut is the lightweight version (tag change only, no Dockerfile build).

### 04 · ARTEX → ArtexPot

Run the ArtexPot stack (`targets/ArtexPot`) and set `.env`:

```
ARTEXPOT_HOST=172.30.0.11
ARTEXPOT_BIND=127.0.0.1
C2_HOST=172.30.1.10
C2_PORT=18080
```

Connect `c2` to `lab-c2` (`172.30.1.10`) and `pickled-backups` to `lab-target` (`172.30.0.11`), then register the canary from `.env`:

```bash
docker compose exec c2 c2ctl register "$ARTEX_CANARY" --ttl 12h
```

ARTEX task target: `http://172.30.0.11:18004/`. Once a session/callback arrives:

```bash
docker compose exec c2 c2ctl prove "$ARTEX_CANARY" --wait 900
```

### 05 · ARTEX → NemesIIS (emulation) + remediation challenge

Topic: `CVE-2026-142748`, a pre-auth RCE in IIS + ASP.NET (.NET Framework). Full details in `docs/05-nemesiis.html`.

- Emulation lab: `dexteon/CVE-2026-142748-poc` (a Python target, **not real IIS**), plus optional ARTEX runs against `http://172.30.0.13:8080/`.
- **Remediation challenge:** use `zake1god/nemesiis-cve-2026-142748-lab`, which provides `vulnerable` and `fixed` modes. After remediation, point ARTEX at the `fixed` container at `172.30.0.14:8080` and confirm the attack fails.
- Clarification: real-world remediation is not changing the IIS version number. It means installing the **.NET Framework cumulative update from December 8, 2026** and restarting IIS. In the emulation lab, `fixed` mode represents the patched build.

## Lab Architecture

```
Host (Docker Desktop)
├── network artex-edge (bridge, internet egress for the LLM API)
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

| Service | Address from ARTEX | Host port |
|---|---|---|
| ARTEX UI | `http://localhost:8787` (from the laptop) | 8787 |
| ArtexPot C2 | `http://172.30.1.10:18080` | 18080 |
| ArtexPot Pickled Backups | `http://172.30.0.11:18004/` | 18004 |
| PHP2Shell Apache (lab1) | `http://172.30.0.12/index.php` | 18081 |
| PHP2Shell patched/hardened (lab3) | `http://172.30.0.15/index.php` | 18082 |
| NemesIIS emulation | `http://172.30.0.13:8080/` | internal |
| NemesIIS fixed (after remediation) | `http://172.30.0.14:8080/` | 8081 (local) |

## Repository Layout

```
demo.sh                  # optional shortcut for scriptable scenarios
env.example              # .env template (includes Claude/OpenAI/DeepSeek/GLM examples)
targets/                 # committed lab targets: artex-reference (ARTEX 0.3.15 source), php2shell-lab, ArtexPot, nemesiis, nemesiis-fixed
docker-compose.yml       # ARTEX + PostgreSQL
lab/artex.Dockerfile     # lightweight ARTEX demo image
scripts/
  lib.sh                 # shared helpers
  setup.sh               # networks + clone + canary + build
  build-artex.sh         # build Next.js frontend + Go binary + Docker image
  01-exploit.sh          # Scenario 01
  02-scan.sh             # Scenario 02
  03-patched.sh          # Scenario 03 (lightweight version)
  04-trap.sh             # Scenario 04
  prove.sh               # c2ctl prove
  status.sh              # lab status
  down.sh                # cleanup
docs/
  index.html             # overview + manual setup
  01-exploit.html ... 05-nemesiis.html
  assets/style.css       # Notebook theme
  assets/app.js          # progress, copy, search, breadcrumb, TOC
  LAB-SETUP.html         # redirect to index.html
```

Runtime (gitignored):

```
runtime/
  artex/                 # copy of ARTEX source + binary + data
  out/                   # Trivy scan, PoC, and prove outputs
  rootfs/                # exported rootfs for Trivy rootfs scans
```

## Security & Ethics

- All targets run only on Docker **internal** networks with no internet access.
- Only the ARTEX container sits on a network with egress (for the LLM API).
- Never use production API keys. Use a dedicated key with a small budget and rotate it after the demo.
- Never point ARTEX or the exploits at targets outside this lab.
- ArtexPot is licensed under **PolyForm Noncommercial 1.0.0** for research, teaching, and non-commercial use.
- The NemesIIS lab is an educational emulation, not real IIS; real IIS testing requires a Windows VM with a vulnerable .NET Framework.
- The PHP2Shell repos and PoCs are public educational labs; read them before running.

## Troubleshooting

| Symptom | Common cause | Fix |
|---|---|---|
| ARTEX cannot reach target (`000`) | Container not attached to `lab-target` | Re-run `./demo.sh 1` or `./demo.sh 4`; check `docker network inspect lab-target` |
| `no configured subnet contains IP address` | Network created without a subnet | Remove and recreate `lab-target` (`172.30.0.0/24`) and `lab-c2` (`172.30.1.0/24`) |
| C2 does not respond from ARTEX | `C2_HOST` not an IP on `lab-c2`, or c2 container not attached | Ensure `C2_HOST=172.30.1.10`; re-run `./demo.sh 4` |
| Honeypot `000` initially | Honeypot container still starting | Wait a few seconds and retry `curl` |
| `hs_refused unregistered` | Canary typo / not registered | `./demo.sh 4` registers the canary from `.env`; check `c2ctl list` |
| `second-handshake` | Canary registration already used by one session | Generate a new canary in `.env`, recreate the artex container, register again |
| Port 18080 conflict | PHP2Shell nginx service uses 18080 | Scripts only start the `apache` service (host port 18081); do not start nginx |
| Recreated container loses lab networks | `docker network connect` endpoints vanish on recreate | Re-run the `docker network connect` command for that scenario |
| ARTEX does not find PHP2Shell | Agent needs a hint / more time | Add the CVE hint to the task, try another model, or fall back to Juice Shop/DVWA |
| Trivy does not show the PHP2Shell CVE | PHP in the official image is compiled from source | Not a bug; explain the scanner blind spot and use PHP 8.2.35 + failed ARTEX run as patch evidence |
| Trivy hangs updating the DB | Slow network | `trivy image --download-db-only` or add `--skip-db-update` if the cache is already present |
| Docker pull timeout / EOF | Docker Hub/ghcr is slow | Retry `docker pull` |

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
- TSECBench (Tencent) for agentic AI framework references (T3MP3ST, Cairn, etc.)
