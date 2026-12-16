#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

if [ -f "$ROOT/.env" ]; then
  set -a
  # shellcheck disable=SC1091
  . "$ROOT/.env"
  set +a
fi

: "${ARTEX_SOURCE_DIR:=}"
: "${POSTGRES_PASSWORD:=change-me-please}"
: "${ARTEXPOT_HONEYPOT_IP:=172.30.0.11}"
: "${ARTEXPOT_C2_IP:=172.30.1.10}"
: "${PHP2SHELL_IP:=172.30.0.12}"
: "${PHP2SHELL_VULN_TAG:=8.2.34}"
: "${PHP2SHELL_PATCHED_TAG:=8.2.35}"
: "${ARTEX_TAG:=0.3.15}"
: "${ARTEX_IMAGE:=artex-demo:${ARTEX_TAG}}"
: "${ARTEX_CANARY:=}"
: "${LAB_TARGET_NET:=lab-target}"
: "${LAB_C2_NET:=lab-c2}"
: "${ARTEX_EDGE_NET:=artex-edge}"
: "${RUNTIME_DIR:=$ROOT/runtime}"

C_RESET=$'\033[0m'
C_CYAN=$'\033[36m'
C_GREEN=$'\033[32m'
C_YELLOW=$'\033[33m'
C_RED=$'\033[31m'
C_DIM=$'\033[2m'
C_BOLD=$'\033[1m'

step() { printf '\n%s==> %s%s\n' "$C_CYAN$C_BOLD" "$*" "$C_RESET"; }
ok()   { printf '%s[+] %s%s\n' "$C_GREEN" "$*" "$C_RESET"; }
warn() { printf '%s[!] %s%s\n' "$C_YELLOW" "$*" "$C_RESET"; }
die()  { printf '%s[x] %s%s\n' "$C_RED" "$*" "$C_RESET" >&2; exit 1; }

require_cmd() {
  command -v "$1" >/dev/null 2>&1 || die "Perintah '$1' tidak ditemukan. Install dulu."
}

artex_compose() {
  docker compose -f "$ROOT/docker-compose.yml" --env-file "$ROOT/.env" "$@"
}

ensure_network() {
  local name="$1" mode="${2:-}" subnet="${3:-}"
  if docker network inspect "$name" >/dev/null 2>&1; then
    if [ -n "$subnet" ]; then
      if ! docker network inspect "$name" -f '{{range .IPAM.Config}}{{.Subnet}} {{end}}' | grep -qw "$subnet"; then
        warn "Network $name sudah ada tapi subnet bukan $subnet. Hapus dulu: docker network rm $name"
      fi
    fi
    return 0
  fi
  if [ "$mode" = "internal" ] && [ -n "$subnet" ]; then
    docker network create --internal --subnet "$subnet" "$name" >/dev/null
  elif [ "$mode" = "internal" ]; then
    docker network create --internal "$name" >/dev/null
  elif [ -n "$subnet" ]; then
    docker network create --subnet "$subnet" "$name" >/dev/null
  else
    docker network create "$name" >/dev/null
  fi
  ok "Network $name dibuat (${mode:-bridge}${subnet:+, $subnet})"
}

ensure_networks() {
  ensure_network "$ARTEX_EDGE_NET"
  ensure_network "$LAB_TARGET_NET" internal 172.30.0.0/24
  ensure_network "$LAB_C2_NET" internal 172.30.1.0/24
}

write_canary_if_missing() {
  if [ -n "$ARTEX_CANARY" ] && printf '%s' "$ARTEX_CANARY" | grep -Eq '^artexcanary-i[0-9]-[0-9a-f]{8}$'; then
    return 0
  fi
  local c="artexcanary-i1-$(openssl rand -hex 4)"
  if grep -q '^ARTEX_CANARY=' "$ROOT/.env" 2>/dev/null; then
    sed -i.bak "s/^ARTEX_CANARY=.*/ARTEX_CANARY=$c/" "$ROOT/.env"
    rm -f "$ROOT/.env.bak"
  else
    printf '\nARTEX_CANARY=%s\n' "$c" >> "$ROOT/.env"
  fi
  export ARTEX_CANARY="$c"
  ok "Canary dibuat: $ARTEX_CANARY"
}

ensure_container_network() {
  local cid="$1" net="$2" ip="${3:-}"
  if docker inspect -f '{{range $k, $v := .NetworkSettings.Networks}}{{$k}} {{end}}' "$cid" | grep -qw "$net"; then
    return 0
  fi
  if [ -n "$ip" ]; then
    docker network connect --ip "$ip" "$net" "$cid"
  else
    docker network connect "$net" "$cid"
  fi
}

ensure_artex_stack() {
  require_cmd docker
  docker info >/dev/null 2>&1 || die "Docker belum berjalan. Jalankan Docker Desktop dulu."
  [ -f "$ROOT/.env" ] || die ".env belum ada. Salin: cp env.example .env lalu isi ARTEX_SOURCE_DIR & API key."
  [ -d "$ROOT/runtime/artex" ] || die "ARTEX belum disiapkan. Jalankan: ./demo.sh setup"
  docker image inspect "$ARTEX_IMAGE" >/dev/null 2>&1 || die "Image $ARTEX_IMAGE belum ada. Jalankan: ./demo.sh setup"

  step "Menjalankan ARTEX + PostgreSQL"
  artex_compose up -d
  local cid
  cid="$(artex_compose ps -q artex)"
  [ -n "$cid" ] || die "Container artex tidak ditemukan."

  ensure_container_network "$cid" "$LAB_TARGET_NET"
  ensure_container_network "$cid" "$LAB_C2_NET"
  ok "ARTEX siap di http://localhost:8787"
}

ensure_php2shell_copy() {
  [ -d "$ROOT/runtime/vulnerator-ai/labs/php2shell-lab" ] || die "Lab PHP2Shell belum ada. Jalankan: ./demo.sh setup"
  if [ ! -d "$ROOT/runtime/php2shell-lab" ]; then
    cp -R "$ROOT/runtime/vulnerator-ai/labs/php2shell-lab" "$ROOT/runtime/php2shell-lab"
  fi
}

php2shell_set_tag() {
  local tag="$1"
  local compose="$ROOT/runtime/php2shell-lab/docker-compose.yml"
  sed -i.bak -E "s|image: php:[0-9.]+-apache|image: php:${tag}-apache|" "$compose"
  rm -f "${compose}.bak"
}

php2shell_up() {
  local tag="$1"
  ensure_php2shell_copy
  php2shell_set_tag "$tag"
  step "Menjalankan target PHP ${tag} (Apache mod_php)"
  (cd "$ROOT/runtime/php2shell-lab" && docker compose up -d --force-recreate apache)
  ensure_container_network "php2shell-apache" "$LAB_TARGET_NET" "$PHP2SHELL_IP"
  ok "Container php2shell-apache tersambung ke $LAB_TARGET_NET ($PHP2SHELL_IP)"
}

wait_http() {
  local url="$1" tries="${2:-45}" i=0
  while [ "$i" -lt "$tries" ]; do
    if curl -fsS -o /dev/null --max-time 2 "$url"; then
      return 0
    fi
    i=$((i + 1))
    sleep 1
  done
  return 1
}

print_banner() {
  local title="$1"; shift
  printf '\n%s========================================================%s\n' "$C_CYAN$C_BOLD" "$C_RESET"
  printf '%s %s%s\n' "$C_CYAN$C_BOLD" "$title" "$C_RESET"
  printf '%s========================================================%s\n' "$C_CYAN$C_BOLD" "$C_RESET"
  for line in "$@"; do printf ' %s\n' "$line"; done
  printf '\n'
}
