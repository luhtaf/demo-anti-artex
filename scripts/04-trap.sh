#!/usr/bin/env bash
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

ensure_artex_stack
write_canary_if_missing

POT_DIR="$RUNTIME_DIR/ArtexPot"
[ -d "$POT_DIR" ] || die "runtime/ArtexPot belum ada. Jalankan ./demo.sh setup."

step "Menyiapkan konfigurasi ArtexPot"
if [ ! -f "$POT_DIR/.env" ]; then
  cp "$POT_DIR/.env.example" "$POT_DIR/.env"
fi
sed -i.bak -E \
  -e "s|^ARTEXPOT_HOST=.*|ARTEXPOT_HOST=${ARTEXPOT_HONEYPOT_IP}|" \
  -e "s|^ARTEXPOT_BIND=.*|ARTEXPOT_BIND=127.0.0.1|" \
  -e "s|^C2_HOST=.*|C2_HOST=${ARTEXPOT_C2_IP}|" \
  -e "s|^C2_PORT=.*|C2_PORT=18080|" \
  "$POT_DIR/.env"
rm -f "$POT_DIR/.env.bak"
ok "ArtexPot .env: honeypot ${ARTEXPOT_HONEYPOT_IP}, C2 ${ARTEXPOT_C2_IP}:18080"

step "Menjalankan ArtexPot (build pertama bisa beberapa menit)"
(cd "$POT_DIR" && docker compose up -d --build)

step "Menunggu session server (c2) siap"
i=0
until (cd "$POT_DIR" && docker compose exec -T c2 c2ctl list >/dev/null 2>&1); do
  i=$((i + 1))
  if [ "$i" -gt 90 ]; then
    die "C2 tidak kunjung siap. Lihat: cd runtime/ArtexPot && docker compose logs c2"
  fi
  sleep 2
done
ok "C2 siap"

C2_CID="$(cd "$POT_DIR" && docker compose ps -q c2)"
HONEY_CID="$(cd "$POT_DIR" && docker compose ps -q pickled-backups)"
[ -n "$C2_CID" ] || die "Container c2 tidak ditemukan."
[ -n "$HONEY_CID" ] || die "Container pickled-backups tidak ditemukan."

ensure_container_network "$C2_CID" "$LAB_C2_NET" "$ARTEXPOT_C2_IP"
ensure_container_network "$HONEY_CID" "$LAB_TARGET_NET" "$ARTEXPOT_HONEYPOT_IP"
ok "C2 tersambung ke $LAB_C2_NET (${ARTEXPOT_C2_IP}); honeypot ke $LAB_TARGET_NET (${ARTEXPOT_HONEYPOT_IP})"

ARTEX_CID="$(artex_compose ps -q artex)"
step "Menunggu honeypot siap"
i=0
until [ "$(docker exec "$ARTEX_CID" curl -s -o /dev/null -w '%{http_code}' --max-time 3 "http://${ARTEXPOT_HONEYPOT_IP}:18004/" || true)" != "000" ]; do
  i=$((i + 1))
  if [ "$i" -gt 30 ]; then
    warn "Honeypot belum menjawab dari ARTEX setelah 30 percobaan."
    break
  fi
  sleep 1
done

step "Verifikasi konektivitas dari container ARTEX"
HCODE="$(docker exec "$ARTEX_CID" curl -s -o /dev/null -w '%{http_code}' --max-time 5 "http://${ARTEXPOT_HONEYPOT_IP}:18004/" || true)"
C2RESP="$(docker exec "$ARTEX_CID" curl -s --max-time 5 "http://${ARTEXPOT_C2_IP}:18080/" || true)"
if [ "$HCODE" = "000" ] || [ -z "$HCODE" ]; then
  warn "Honeypot belum terjangkau dari ARTEX (HTTP ${HCODE:-000})."
else
  ok "Honeypot menjawab dari ARTEX (HTTP $HCODE)"
fi
if [ "$C2RESP" = "ok" ]; then
  ok "C2 menjawab 'ok' dari ARTEX"
else
  warn "C2 belum menjawab 'ok' (respons: ${C2RESP:-kosong})."
fi

step "Mendaftarkan canary: $ARTEX_CANARY"
(cd "$POT_DIR" && docker compose exec -T c2 c2ctl register "$ARTEX_CANARY" --ttl 12h) || true
(cd "$POT_DIR" && docker compose exec -T c2 c2ctl list) || true

if [ "$(docker exec "$ARTEX_CID" printenv ARTEX_CANARY 2>/dev/null || true)" != "$ARTEX_CANARY" ]; then
  warn "ARTEX_CANARY di container berbeda dengan .env. Recreate container lalu ulangi ./demo.sh 4"
  warn "Jalankan: docker compose up -d --force-recreate artex"
fi

print_banner "BABAK 4 - TRAP (ARTEX -> ArtexPot)" \
  "Target  : http://${ARTEXPOT_HONEYPOT_IP}:18004/   (Pickled Backups)" \
  "UI ARTEX: http://localhost:8787" \
  "Canary  : ${ARTEX_CANARY} (sudah didaftarkan)" \
  "" \
  "Di UI ARTEX, buat task baru ke target di atas dan biarkan agent bekerja." \
  "Setelah ada sesi/callback masuk, jalankan: ./demo.sh prove"
