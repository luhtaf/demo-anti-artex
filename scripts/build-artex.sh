#!/usr/bin/env bash
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

require_cmd docker
require_cmd node
require_cmd npm
require_cmd go

docker info >/dev/null 2>&1 || die "Docker belum berjalan. Jalankan Docker Desktop dulu."

SRC="$RUNTIME_DIR/artex"
[ -d "$SRC" ] || die "runtime/artex belum ada. Jalankan ./demo.sh setup."

step "Membangun frontend ARTEX (Next.js static export)"
(
  cd "$SRC/web"
  if [ ! -d node_modules ]; then
    npm ci --no-audit --no-fund
  fi
  if [ ! -d out ]; then
    npm run build:static
  fi
)
mkdir -p "$SRC/server/webui"
rm -rf "$SRC/server/webui/dist"
cp -R "$SRC/web/out" "$SRC/server/webui/dist"
ok "Frontend siap di server/webui/dist"

case "$(uname -m)" in
  arm64|aarch64) ARCH=arm64 ;;
  x86_64|amd64) ARCH=amd64 ;;
  *) die "Arsitektur tidak dikenal: $(uname -m)" ;;
esac
mkdir -p "$SRC/dist/$ARCH"

if [ ! -x "$SRC/dist/$ARCH/artex" ] || [ "${FORCE_REBUILD:-0}" = "1" ]; then
  step "Build binary Linux/$ARCH ARTEX 0.3.15 (embedui)"
  (
    cd "$SRC"
    CGO_ENABLED=0 GOOS=linux GOARCH="$ARCH" go build -tags embedui -o "dist/$ARCH/artex" ./cmd/artex
  )
else
  ok "Binary runtime/artex/dist/$ARCH/artex sudah ada (pakai FORCE_REBUILD=1 untuk build ulang)"
fi

step "Build image Docker $ARTEX_IMAGE"
docker build \
  -f "$ROOT/lab/artex.Dockerfile" \
  --build-arg TARGETARCH="$ARCH" \
  -t "$ARTEX_IMAGE" \
  "$ROOT"
ok "Image $ARTEX_IMAGE siap"
