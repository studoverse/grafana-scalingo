#!/usr/bin/env bash
# Grafana is only reachable through the Cloudflare Tunnel (behind Cloudflare Access):
# it listens on localhost and the app has no web process, so Scalingo does not route to it.
set -euo pipefail

: "${TUNNEL_TOKEN:?TUNNEL_TOKEN must be set to the Cloudflare Tunnel token}"

# Set here instead of as app env vars, so switching back to the web process needs no env changes.
export GF_SERVER_HTTP_ADDR=127.0.0.1
export GF_SERVER_HTTP_PORT=3000
export GF_SERVER_DOMAIN=stats.studo.com
export GF_SERVER_ROOT_URL=https://stats.studo.com

cloudflared tunnel --no-autoupdate run &
cloudflared_pid=$!
grafana server &
grafana_pid=$!

stopping=0
trap 'stopping=1; kill -TERM "$cloudflared_pid" "$grafana_pid" 2>/dev/null' TERM INT

# Without a web process Scalingo has no health check, so exit as soon as one of them dies
# and let Scalingo restart the container instead of running without tunnel or without Grafana.
wait -n "$cloudflared_pid" "$grafana_pid" || true
kill -TERM "$cloudflared_pid" "$grafana_pid" 2>/dev/null || true
wait || true
exit $(( stopping ? 0 : 1 ))
