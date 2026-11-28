#!/bin/sh
# Applies all cluster configuration for the lab. POSIX sh, safe to re-run.
#
#   Inside Docker Compose:  OS_URL=http://opensearch:9200  DASH_URL=http://dashboards:5601
#   From your host:         sh setup/bootstrap.sh     (defaults to localhost)

set -eu

OS_URL="${OS_URL:-http://localhost:9200}"
DASH_URL="${DASH_URL:-http://localhost:5601}"
DIR="$(cd "$(dirname "$0")" && pwd)"
export OS_URL DASH_URL

wait_for() {
  name="$1"; url="$2"; tries=60
  echo "Waiting for $name at $url ..."
  while [ "$tries" -gt 0 ]; do
    if curl -fsS -o /dev/null "$url"; then
      echo "$name is up."
      return 0
    fi
    tries=$((tries - 1))
    sleep 5
  done
  echo "Timed out waiting for $name" >&2
  return 1
}

wait_for "OpenSearch" "$OS_URL/_cluster/health"
wait_for "OpenSearch Dashboards" "$DASH_URL/api/status" || echo "Dashboards not ready, index patterns will be skipped."

# 1. Shared ingest pipeline (referenced by the data stream template).
echo "-> ingest pipeline"
curl -fsS -X PUT "$OS_URL/_ingest/pipeline/app-logs-pipeline" \
  -H 'Content-Type: application/json' --data-binary "@$DIR/01-ingest-pipeline.json"
echo

# 2. Onboard the sample source in dev and prod (same flow you repeat for every new source).
sh "$DIR/onboard-source.sh" dev  webapp 14d
sh "$DIR/onboard-source.sh" prod webapp 90d

# 3. Alerting monitor. Skipped if one with the same name exists.
if curl -fsS -X POST "$OS_URL/_plugins/_alerting/monitors/_search" \
     -H 'Content-Type: application/json' \
     -d '{"query":{"match_phrase":{"monitor.name":"webapp high error count"}}}' \
   | grep -q '"value":0'; then
  echo "-> alerting monitor"
  curl -fsS -X POST "$OS_URL/_plugins/_alerting/monitors" \
    -H 'Content-Type: application/json' --data-binary "@$DIR/04-alert-monitor.json"
  echo
else
  echo "-> alerting monitor already exists, skipping"
fi

echo "Bootstrap complete."
