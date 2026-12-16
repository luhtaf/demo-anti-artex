#!/usr/bin/env bash
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

require_cmd trivy
IMAGE="php:${PHP2SHELL_VULN_TAG}-apache"
OUT="$RUNTIME_DIR/out/trivy-${PHP2SHELL_VULN_TAG}.txt"
mkdir -p "$RUNTIME_DIR/out"

print_banner "BABAK 2 - SCAN TRIVY (${IMAGE})" \
  "Tidak menyalakan lab/container baru; scan image yang sama dengan task babak 1." \
  "Image target: ${IMAGE}" \
  "Output disimpan ke: runtime/out/trivy-${PHP2SHELL_VULN_TAG}.txt" \
  ""

SKIP_FLAG=""
if [ "${TRIVY_SKIP_DB_UPDATE:-0}" = "1" ]; then
  SKIP_FLAG="--skip-db-update"
fi
set +e
trivy image $SKIP_FLAG --severity CRITICAL,HIGH "$IMAGE" | tee "$OUT"
RC=${PIPESTATUS[0]}
set -e
if [ "$RC" -ne 0 ]; then
  warn "Trivy keluar dengan kode $RC. Periksa koneksi DB Trivy / Docker."
  warn "Kalau jaringan lambat, pakai DB cache: TRIVY_SKIP_DB_UPDATE=1 ./demo.sh 2"
fi

echo
step "Ringkasan temuan"
grep -E '^Total:' "$OUT" | tail -1 || true
echo
if grep -qE "CVE-2026-109618|CVE-2026-109619" "$OUT"; then
  ok "CVE PHP2Shell terdeteksi Trivy:"
  grep -E "CVE-2026-109618|CVE-2026-109619" "$OUT" | head -6
else
  warn "CVE-2026-109618 / CVE-2026-109619 tidak muncul di daftar Trivy."
  warn "Penyebab umum: PHP di image resmi (php:8.2.34-apache) dikompilasi dari source,"
  warn "bukan paket OS, sehingga tidak ada metadata versi PHP yang dibaca Trivy."
  warn "Yang terlihat justru CVE lama dari paket OS/base image (mis. apache2/debian) di output di atas."
  warn "Ini justru poin penting: scanner hanya melihat apa yang tercatat di package/SBOM."
fi

printf '\nLanjut: %s./demo.sh 3%s untuk simulasi patch ke PHP %s.\n\n' "$C_CYAN" "$C_RESET" "$PHP2SHELL_PATCHED_TAG"
