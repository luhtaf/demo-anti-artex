# syntax=docker/dockerfile:1
# Image demo ringan untuk ARTEX 0.3.15 (binary sudah dibuild oleh scripts/build-artex.sh).
FROM debian:bookworm-slim

ARG TARGETARCH=arm64

RUN apt-get update && apt-get install -y --no-install-recommends \
      ca-certificates ripgrep curl wget vim git jq unzip \
      dnsutils iputils-ping netcat-openbsd whois nmap \
      python3 python3-pip python3-venv \
    && rm -rf /var/lib/apt/lists/*

WORKDIR /app

COPY runtime/artex/dist/${TARGETARCH}/artex /app/artex
COPY runtime/artex/start.sh /app/start.sh
COPY runtime/artex/skills/ /app/skills/

RUN chmod +x /app/artex /app/start.sh

VOLUME ["/app/data"]
EXPOSE 8787 8788

ENTRYPOINT ["/app/start.sh"]
CMD ["-addr", ":8787", "-proxy", ":8788"]
