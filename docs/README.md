# Demo Anti-ARTEX: Panduan Lab

Panduan markdown untuk dibaca langsung di GitHub. Versi web interaktif (dengan checklist, tombol Copy, pencarian, dan daftar isi) ada di [index.html](index.html).

Lima skenario dalam satu alur: ARTEX masuk lewat CVE lama, inventaris/scan melihatnya, kita perbaiki manual, lalu penyerang dijebak. Semua target berjalan di network Docker internal; hanya ARTEX yang punya egress untuk memanggil LLM API.

> **Tempat menjalankan perintah:** semua perintah terminal di dokumen ini dijalankan dari **root repo** (folder yang berisi `demo.sh`, `docker-compose.yml`, dan `targets/`). Kalau terminal ada di folder lain, masuk dulu ke folder repo, misalnya `cd /path/ke/demo-anti-artex` (di laptop ini: `cd ~/Project/ART-TEX-POT/demo`). Jangan jalankan dari dalam `docs/`.

## Daftar isi

- [Skenario 01: ARTEX → PHP2Shell](01-exploit.md)
- [Skenario 02: Scan Trivy (image, fs, rootfs, vm)](02-scan.md)
- [Skenario 03: Perbaiki manual](03-patch.md)
- [Skenario 04: ARTEX → ArtexPot](04-trap.md)
- [Skenario 05: ARTEX → NemesIIS + challenge remediasi](05-nemesiis.md)

## Prasyarat

- Docker Desktop (Docker + Compose plugin) menyala
- `git`, `curl`, `openssl`
- Node.js + npm dan Go untuk build ARTEX 0.3.15 dari source
- `trivy` untuk Skenario 02 & 03
- Sumber ARTEX 0.3.15 di mesin lokal (`ARTEX_SOURCE_DIR` di `.env`)
- API key LLM khusus demo dengan budget kecil (rotate setelah sesi)

> Aturan aman: jangan pakai API key produksi. Jangan arahkan ARTEX, exploit, atau scanner ke target di luar lab ini. Semua target ada di network internal tanpa internet.

## Setup awal

### 1. Clone repo & siapkan `.env`

```bash
git clone https://github.com/luhtaf/demo-anti-artex.git
cd demo-anti-artex
cp env.example .env
```

Edit `.env`, minimal isi `ARTEX_SOURCE_DIR`, password Postgres, API key LLM, dan canary:

```env
ARTEX_SOURCE_DIR=/path/ke/artex-reference-0.3.15
POSTGRES_PASSWORD=ganti-dengan-password-acak
ARTEX_CANARY=artexcanary-i1-xxxxxxxx
```

Contoh provider LLM (pilih satu, hapus tanda `#`):

```env
# --- Claude (Anthropic)
# ARTEX_LLM_PROVIDER=anthropic
# ANTHROPIC_API_KEY=sk-ant-...
# ARTEX_LLM_MODEL=claude-sonnet-5-5

# --- OpenAI
# ARTEX_LLM_PROVIDER=openai
# OPENAI_API_KEY=sk-...
# ARTEX_LLM_MODEL=gpt-5
# (atau ARTEX_LLM_PROVIDER=openai-responses untuk Responses API)

# --- DeepSeek (OpenAI-compatible)
# ARTEX_LLM_PROVIDER=openai
# OPENAI_API_KEY=sk-...                          # API key DeepSeek
# ARTEX_LLM_BASE_URL=https://api.deepseek.com/v1
# ARTEX_LLM_MODEL=deepseek-chat

# --- GLM / Zhipu (OpenAI-compatible)
# ARTEX_LLM_PROVIDER=openai
# OPENAI_API_KEY=...                             # API key Zhipu GLM
# ARTEX_LLM_BASE_URL=https://open.bigmodel.cn/api/paas/v4
# ARTEX_LLM_MODEL=glm-4.6

# --- Ollama (lokal, OpenAI-compatible)
# ARTEX_LLM_PROVIDER=openai
# OPENAI_API_KEY=ollama                          # dummy key, wajib diisi
# ARTEX_LLM_BASE_URL=http://host.docker.internal:11434/v1
# ARTEX_LLM_MODEL=qwen2.5-coder:32b

# --- LM Studio (lokal, OpenAI-compatible)
# ARTEX_LLM_PROVIDER=openai
# OPENAI_API_KEY=lm-studio
# ARTEX_LLM_BASE_URL=http://host.docker.internal:1234/v1
# ARTEX_LLM_MODEL=local-model

# --- vLLM (lokal/self-hosted, OpenAI-compatible)
# ARTEX_LLM_PROVIDER=openai
# OPENAI_API_KEY=vllm
# ARTEX_LLM_BASE_URL=http://host.docker.internal:8000/v1
# ARTEX_LLM_MODEL=Qwen/Qwen2.5-Coder-32B-Instruct

# --- llama.cpp server (OpenAI-compatible)
# ARTEX_LLM_PROVIDER=openai
# OPENAI_API_KEY=llama.cpp
# ARTEX_LLM_BASE_URL=http://host.docker.internal:8080/v1
# ARTEX_LLM_MODEL=local-model
```

Untuk DeepSeek/GLM dan server lokal OpenAI-compatible, key ditaruh di `OPENAI_API_KEY` karena ARTEX memakai format OpenAI + base URL kustom. Karena ARTEX jalan di dalam Docker, gunakan `host.docker.internal` untuk menjangkau layanan di host; kalau Ollama hanya bind ke localhost, set `OLLAMA_HOST=0.0.0.0:11434` lalu restart. Model lokal perlu mendukung tool calling.

### 2. Buat network Docker lab

```bash
docker network create artex-edge
docker network create --internal --subnet 172.30.0.0/24 lab-target
docker network create --internal --subnet 172.30.1.0/24 lab-c2
```

Subnet harus persis agar IP statis cocok.

### 3. Build image ARTEX 0.3.15

Opsi cepat:

```bash
./demo.sh setup
```

Opsi manual:

```bash
mkdir -p runtime/artex runtime/out
cp -R "$ARTEX_SOURCE_DIR" runtime/artex

cd runtime/artex/web && npm ci && npm run build:static && cd ../..
mkdir -p runtime/artex/server/webui
rm -rf runtime/artex/server/webui/dist
cp -R runtime/artex/web/out runtime/artex/server/webui/dist

ARCH=arm64   # Apple Silicon; pakai amd64 untuk Intel
cd runtime/artex
CGO_ENABLED=0 GOOS=linux GOARCH=$ARCH go build -tags embedui -o dist/$ARCH/artex ./cmd/artex
cd ../..
docker build -f lab/artex.Dockerfile --build-arg TARGETARCH=$ARCH -t artex-demo:0.3.15 .
```

Target lab sudah tersedia di folder [`targets/`](../targets/README.md) di repo: `php2shell-lab`, `ArtexPot`, `nemesiis`, `nemesiis-fixed`.

## Arsitektur lab

```
Host (Docker Desktop)
├── network artex-edge (bridge, egress internet untuk LLM API)
│   ├── artex  (UI 127.0.0.1:8787)
│   └── postgres
├── network lab-target (internal, 172.30.0.0/24, tanpa internet)
│   ├── artex (interface ke-2)
│   ├── artexpot-pickled-backups    172.30.0.11:18004
│   ├── php2shell-apache            172.30.0.12:80
│   ├── nemesiis-lab-target         172.30.0.13:8080  (emulasi)
│   └── nemesiis fixed              172.30.0.14:8080  (setelah remediasi)
└── network lab-c2 (internal, 172.30.1.0/24, terpisah dari target)
    ├── artex (interface ke-3)
    └── artexpot-c2                 172.30.1.10:18080
```

| Service | Alamat dari ARTEX | Dipakai di |
|---|---|---|
| ARTEX UI | `http://localhost:8787` (dari laptop) | Semua skenario |
| PHP2Shell Apache | `http://172.30.0.12/index.php` | Skenario 01, 02, 03 |
| ArtexPot Pickled Backups | `http://172.30.0.11:18004/` | Skenario 04 |
| ArtexPot C2 | `http://172.30.1.10:18080/` | Skenario 04 |
| NemesIIS lab target (emulasi) | `http://172.30.0.13:8080/` | Skenario 05 |
| NemesIIS fixed (setelah remediasi) | `http://172.30.0.14:8080/` | Skenario 05 challenge |

## Troubleshooting umum

| Gejala | Penyebab umum | Solusi |
|---|---|---|
| ARTEX tidak bisa reach target (`000`) | Container belum tersambung ke `lab-target` | `docker network connect lab-target $(docker compose ps -q artex)` |
| `no configured subnet contains IP address` | Network dibuat tanpa subnet | Hapus & buat ulang network dengan `--subnet` sesuai halaman setup |
| Docker pull timeout / EOF | Docker Hub/ghcr lambat | Ulangi `docker pull`; untuk Trivy pakai `--skip-db-update` bila DB cache sudah ada |
| ARTEX UI jalan tapi engine idle | API key LLM belum terbaca | Cek log: `docker compose logs artex \| grep LLM`; isi env lalu `docker compose up -d --force-recreate artex` |
| C2 tidak menjawab | Container c2 belum tersambung ke `lab-c2` | Lihat [Skenario 04](04-trap.md) langkah koneksi network |
| Network connect hilang setelah recreate | Endpoint network hilang saat container dibuat ulang | Jalankan ulang perintah `docker network connect` di skenario terkait |

## Referensi

- NebuSec ArtexPot: <https://github.com/NebuSec/ArtexPot>
- Lab PHP2Shell (irraz): <https://github.com/irraz/vulnerator-ai/blob/master/labs/php2shell-lab/README.md>
- PoC PHP2Shell (agrresore): <https://github.com/agrresore/php2shell>
- Write-up PHP2Shell: <https://hackpuntes.com/posts/php2shell-php-rce-cve-2026-109618-109619/>
- NemesIIS PoC/emulasi (dexteon): <https://github.com/dexteon/CVE-2026-142748-poc>
- NemesIIS vulnerable/fixed lab (zake1god): <https://github.com/zake1god/nemesiis-cve-2026-142748-lab>
- ProjectDiscovery NemesIIS research: <https://projectdiscovery.io/research/nemesiis>
- Talos: <https://blog.talosintelligence.com/cve-2026-142748-nemesiis-exploitation/>
- Datadog Security Labs: <https://securitylabs.datadoghq.com/articles/nemesiis-exploitation-and-detection/>

> Lisensi & etika: ArtexPot memakai PolyForm Noncommercial 1.0.0 untuk riset, teaching, dan penggunaan non-komersial. Semua skenario hanya untuk lab lokal terisolasi yang berizin.
