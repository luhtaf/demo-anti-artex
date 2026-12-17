#!/usr/bin/env bash
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

require_cmd docker
require_cmd curl
require_cmd openssl

docker info >/dev/null 2>&1 || die "Docker belum berjalan. Jalankan Docker Desktop dulu."
docker compose version >/dev/null 2>&1 || die "Docker Compose plugin tidak ditemukan."

if [ ! -f "$ROOT/.env" ]; then
  cp "$ROOT/env.example" "$ROOT/.env"
  warn ".env dibuat dari env.example. Edit dulu: isi ARTEX_SOURCE_DIR dan API key LLM, lalu jalankan ./demo.sh setup lagi."
  exit 1
fi

# Resolve relative ARTEX_SOURCE_DIR against repo root
case "$ARTEX_SOURCE_DIR" in
  /*) ;;
  *) ARTEX_SOURCE_DIR="$ROOT/$ARTEX_SOURCE_DIR" ;;
esac
[ -d "$ARTEX_SOURCE_DIR" ] || die "ARTEX_SOURCE_DIR tidak ditemukan: $ARTEX_SOURCE_DIR (default repo: targets/artex-reference)"

if [ "$POSTGRES_PASSWORD" = "change-me-please" ]; then
  warn "POSTGRES_PASSWORD masih default (change-me-please). Aman untuk lab lokal, tapi sebaiknya diganti."
fi

step "Menyiapkan network Docker"
ensure_networks

step "Menyiapkan runtime"
mkdir -p "$RUNTIME_DIR/out" "$RUNTIME_DIR/artex/data"

if [ ! -d "$RUNTIME_DIR/artex" ]; then
  cp -R "$ARTEX_SOURCE_DIR" "$RUNTIME_DIR/artex"
  ok "Sumber ARTEX disalin ke runtime/artex"
else
  ok "runtime/artex sudah ada; memakai salinan yang ada"
fi

for d in php2shell-lab ArtexPot nemesiis nemesiis-fixed; do
  [ -d "$TARGETS_DIR/$d" ] || die "Folder target hilang: targets/$d"
done
ok "Target lab tersedia di targets/ (php2shell-lab, ArtexPot, nemesiis, nemesiis-fixed)"

write_canary_if_missing

step "Build image ARTEX 0.3.15"
bash "$ROOT/scripts/build-artex.sh"

printf '\n%sSetup selesai.%s Jalankan salah satu babak:\n' "$C_GREEN$C_BOLD" "$C_RESET"
printf '  ./demo.sh 1     # Exploit: ARTEX -> PHP2Shell 8.2.34\n'
printf '  ./demo.sh 2     # Scan: Trivy\n'
printf '  ./demo.sh 3     # Patch: PHP2Shell 8.2.35 + ARTEX ulang\n'
printf '  ./demo.sh 4     # Trap: ARTEX -> ArtexPot\n'
printf '  ./demo.sh status\n'
