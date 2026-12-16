#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"

usage() {
  cat <<'EOF'
Lab demo: ARTEX vs PHP2Shell, Trivy, dan ArtexPot

Panduan web lengkap (5 skenario + challenge): docs/index.html

Pemakaian:
  ./demo.sh setup       Siapkan network, clone dependensi, build image ARTEX
  1 | exploit           Skenario 01: ARTEX -> PHP2Shell 8.2.34
  2 | scan              Skenario 02: scan Trivy image target
  3 | patched           Skenario 03: ganti target ke PHP 8.2.35, scan ulang, ARTEX ulang
  4 | trap              Skenario 04: ARTEX -> ArtexPot (honeypot + C2)
  prove [timeout]       Jalankan c2ctl prove untuk canary (default 900 dtk)
  status                Lihat status container & alamat target
  docs                  Buka panduan web di browser
  down [--wipe]         Hentikan semua stack (--wipe juga hapus network)

Skenario 05 (ARTEX -> NemesIIS + challenge remediasi) dijalankan manual:
  lihat docs/05-nemesiis.html

Before first run:
  cp env.example .env   # lalu isi ARTEX_SOURCE_DIR + API key LLM
EOF
}

cmd="${1:-help}"
case "$cmd" in
  setup)          bash scripts/setup.sh ;;
  1|exploit)      bash scripts/01-exploit.sh ;;
  2|scan)         bash scripts/02-scan.sh ;;
  3|patched)      bash scripts/03-patched.sh ;;
  4|trap)         bash scripts/04-trap.sh ;;
  prove)          shift || true; bash scripts/prove.sh "${1:-900}" ;;
  docs|web)       open docs/index.html 2>/dev/null || echo "Buka file: $(pwd)/docs/index.html" ;;
  status)         bash scripts/status.sh ;;
  down|cleanup)   shift || true; bash scripts/down.sh "${1:-}" ;;
  help|-h|--help) usage ;;
  *) usage; exit 1 ;;
esac
