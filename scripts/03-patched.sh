#!/usr/bin/env bash
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

ensure_artex_stack
php2shell_up "$PHP2SHELL_PATCHED_TAG"

step "Memeriksa versi PHP pada target yang sudah dipatch"
if ! wait_http "http://127.0.0.1:18081/index.php"; then
  warn "Target Apache belum menjawab di host; cek log: docker logs php2shell-apache"
fi
ARTEX_CID="$(artex_compose ps -q artex)"
CODE="$(docker exec "$ARTEX_CID" curl -s -o /dev/null -w '%{http_code}' --max-time 5 "http://${PHP2SHELL_IP}/index.php" || true)"
if [ "$CODE" = "200" ]; then
  ok "ARTEX bisa menjangkau target (HTTP $CODE)"
else
  warn "ARTEX belum bisa menjangkau target (HTTP ${CODE:-000})."
fi
docker exec "$ARTEX_CID" curl -s --max-time 5 "http://${PHP2SHELL_IP}/index.php" | head -5 || true

if command -v trivy >/dev/null 2>&1; then
  IMAGE="php:${PHP2SHELL_PATCHED_TAG}-apache"
  OUT="$RUNTIME_DIR/out/trivy-${PHP2SHELL_PATCHED_TAG}.txt"
  mkdir -p "$RUNTIME_DIR/out"
  SKIP_FLAG=""
  if [ "${TRIVY_SKIP_DB_UPDATE:-0}" = "1" ]; then
    SKIP_FLAG="--skip-db-update"
  fi
  step "Scan ulang dengan Trivy: ${IMAGE}"
  set +e
  trivy image $SKIP_FLAG --severity CRITICAL,HIGH "$IMAGE" | tee "$OUT"
  set -e
  echo
  grep -E '^Total:' "$OUT" | tail -1 || true
  if grep -qE "CVE-2026-109618|CVE-2026-109619" "$OUT"; then
    warn "CVE PHP2Shell masih muncul di image ${IMAGE}."
  else
    ok "CVE-2026-109618 / CVE-2026-109619 tidak muncul di output Trivy ${IMAGE}."
    warn "Catatan: PHP image resmi dikompilasi dari source; Trivy tidak membaca versi PHPnya."
    warn "Tunjukkan juga bahwa target sudah melaporkan versi PHP ${PHP2SHELL_PATCHED_TAG} dan ARTEX gagal."
  fi
fi

print_banner "BABAK 3 - PATCH (target sekarang PHP ${PHP2SHELL_PATCHED_TAG})" \
  "Target  : http://${PHP2SHELL_IP}/index.php  (sama seperti babak 1)" \
  "UI ARTEX: http://localhost:8787" \
  "" \
  "Jalankan ulang task ARTEX ke target yang sama." \
  "Hasil yang diharapkan: agent gagal menemukan jalur exploit yang sama." \
  "Lanjut: ./demo.sh 4"
