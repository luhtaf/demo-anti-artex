#!/usr/bin/env bash
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

ensure_artex_stack

PATCH_DIR="$TARGETS_DIR/php2shell-lab-patched"
[ -d "$PATCH_DIR" ] || die "targets/php2shell-lab-patched belum ada di repo."

step "Menjalankan lab3 target (patched + hardened) via docker compose"
(cd "$PATCH_DIR" && docker compose up -d --build)
ensure_container_network "php2shell-patched" "$LAB_TARGET_NET" "172.30.0.15"
step "Memeriksa versi PHP pada lab3 target"
wait_http "http://127.0.0.1:18082/index.php" 60 || warn "Target patched belum menjawab di host; cek log: docker compose -f targets/php2shell-lab-patched/docker-compose.yml logs apache"
ARTEX_CID="$(artex_compose ps -q artex)"
CODE="$(docker exec "$ARTEX_CID" curl -s -o /dev/null -w '%{http_code}' --max-time 5 "http://172.30.0.15/index.php" || true)"
if [ "$CODE" = "200" ]; then
  ok "ARTEX bisa menjangkau lab3 target (HTTP $CODE)"
else
  warn "ARTEX belum bisa menjangkau lab3 target (HTTP ${CODE:-000})."
fi
docker exec "$ARTEX_CID" curl -s --max-time 5 "http://172.30.0.15/index.php" | head -5 || true

if command -v trivy >/dev/null 2>&1; then
  IMAGE="$(docker inspect -f '{{.Config.Image}}' php2shell-patched 2>/dev/null || echo php2shell-patched:8.2.35)"
  OUT="$RUNTIME_DIR/out/trivy-image-patched.txt"
  mkdir -p "$RUNTIME_DIR/out"
  SKIP_FLAG=""
  if [ "${TRIVY_SKIP_DB_UPDATE:-0}" = "1" ]; then
    SKIP_FLAG="--skip-db-update"
  fi
  step "Scan Trivy image lab3: ${IMAGE}"
  set +e
  trivy image $SKIP_FLAG --severity CRITICAL,HIGH "$IMAGE" | tee "$OUT"
  set -e
  echo
  grep -E '^Total:' "$OUT" | tail -1 || true
  warn "Catatan: PHP image resmi dikompilasi dari source; Trivy tidak membaca versi PHPnya."
  warn "Tunjukkan juga bahwa target lab3 melaporkan PHP 8.2.35, upload_progress off, dan ARTEX gagal."
fi

print_banner "BABAK 3 - LAB3 TARGET (patched + hardened)" \
  "Target  : http://172.30.0.15/index.php  (host 127.0.0.1:18082)" \
  "UI ARTEX: http://localhost:8787" \
  "" \
  "Buat task ARTEX baru ke target lab3 dengan goal yang sama seperti Skenario 01." \
  "Hasil yang diharapkan: agent gagal / 0 finding dan tidak ada webshell baru." \
  "Lanjut: ./demo.sh 4"
