#!/usr/bin/env bash
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

MODE="${1:-}"

step "Menghentikan ARTEX + PostgreSQL"
if [ -f "$ROOT/.env" ]; then
  if [ "$MODE" = "--wipe" ]; then
    artex_compose down -v 2>/dev/null || true
  else
    artex_compose down 2>/dev/null || true
  fi
fi

if [ -d "$RUNTIME_DIR/ArtexPot" ]; then
  step "Menghentikan ArtexPot"
  (cd "$RUNTIME_DIR/ArtexPot" && docker compose --profile demo down -v --remove-orphans) || true
fi

if [ -d "$RUNTIME_DIR/php2shell-lab" ]; then
  step "Menghentikan PHP2Shell"
  (cd "$RUNTIME_DIR/php2shell-lab" && docker compose down) || true
fi

if [ "$MODE" = "--wipe" ]; then
  step "Menghapus network lab"
  docker network rm "$LAB_TARGET_NET" "$LAB_C2_NET" "$ARTEX_EDGE_NET" 2>/dev/null || true
  ok "Network lab dihapus."
fi

ok "Selesai. Data runtime tetap di runtime/ (hapus manual bila perlu)."
