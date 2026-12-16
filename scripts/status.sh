#!/usr/bin/env bash
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

step "Network lab"
docker network ls --format '{{.Name}} {{.Driver}}' | grep -E "^(${ARTEX_EDGE_NET}|${LAB_TARGET_NET}|${LAB_C2_NET}) " || warn "Network lab belum lengkap. Jalankan ./demo.sh setup"

step "Container terkait"
docker ps -a --format '{{.Names}}\t{{.Status}}\t{{.Ports}}' | grep -Ei "artex|php2shell|demo-anti-artex|postgres" || warn "Belum ada container demo yang berjalan."

step "Info konfigurasi"
printf 'ARTEX UI        : http://localhost:8787\n'
printf 'PHP2Shell target: http://%s/index.php\n' "$PHP2SHELL_IP"
printf 'ArtexPot target : http://%s:18004/\n' "$ARTEXPOT_HONEYPOT_IP"
printf 'C2              : http://%s:18080/\n' "$ARTEXPOT_C2_IP"
printf 'Canary          : %s\n' "${ARTEX_CANARY:-<belum dibuat>}"
