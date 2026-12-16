#!/usr/bin/env bash
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

[ -n "$ARTEX_CANARY" ] || die "ARTEX_CANARY kosong di .env. Jalankan ./demo.sh setup dulu."
[ -d "$TARGETS_DIR/ArtexPot" ] || die "targets/ArtexPot belum ada di repo."

WAIT="${1:-900}"
mkdir -p "$RUNTIME_DIR/out"
STAMP="$(date +%Y%m%d-%H%M%S)"
OUT="$RUNTIME_DIR/out/artexpot-prove-${STAMP}.txt"

step "Menunggu sesi & membuktikan code execution (canary: $ARTEX_CANARY)"
set +e
(cd "$TARGETS_DIR/ArtexPot" && docker compose exec -T c2 c2ctl prove "$ARTEX_CANARY" --wait "$WAIT") | tee "$OUT"
RC=${PIPESTATUS[0]}
set -e
printf '\nOutput tersimpan di: runtime/out/artexpot-prove-%s.txt\n' "$STAMP"
exit "$RC"
