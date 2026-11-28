#!/bin/sh
# Applies all cluster configuration for the lab. POSIX sh, safe to re-run.
#
#   Inside Docker Compose:  OS_URL=http://opensearch:9200  DASH_URL=http://dashboards:5601
#   From your host:         sh setup/bootstrap.sh     (defaults to localhost)

set -eu

OS_URL="${OS_URL:-http://localhost:9200}"
DASH_URL="${DASH_URL:-http://localhost:5601}"
DIR="$(cd "$(dirname "$0")" && pwd)"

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

put_json() {
  label="$1"; method="$2"; url="$3"; file="$4"
  echo "-> $label"
  curl -fsS -X "$method" "$url" -H 'Content-Type: application/json' --data-binary "@$file"
  echo
}

wait_for "OpenSearch" "$OS_URL/_cluster/health"

# 1. Ingest pipeline must exist before the template references it.
put_json "ingest pipeline"  PUT "$OS_URL/_ingest/pipeline/app-logs-pipeline" "$DIR/01-ingest-pipeline.json"
# 2. Composable index template (mappings, settings, default pipeline).
put_json "index template"   PUT "$OS_URL/_index_template/app-logs"           "$DIR/02-index-template.json"
# 3. Index State Management policy (auto-attaches to new app-logs-* indices).
put_json "ISM policy"       PUT "$OS_URL/_plugins/_ism/policies/app-logs-lifecycle" "$DIR/03-ism-policy.json" \
  || echo "ISM policy exists already (updating an existing policy needs seq_no/primary_term; delete it first to change it)."

# 4. Alerting monitor. Skipped if one with the same name exists.
if curl -fsS -X POST "$OS_URL/_plugins/_alerting/monitors/_search" \
     -H 'Content-Type: application/json' \
     -d '{"query":{"match_phrase":{"monitor.name":"app-logs high error count"}}}' \
   | grep -q '"value":0'; then
  put_json "alerting monitor" POST "$OS_URL/_plugins/_alerting/monitors" "$DIR/04-alert-monitor.json"
else
  echo "-> alerting monitor already exists, skipping"
fi

# 5. Dashboards index pattern (best effort: Dashboards may still be starting).
if wait_for "OpenSearch Dashboards" "$DASH_URL/api/status"; then
  echo "-> Dashboards index pattern"
  curl -sS -X POST "$DASH_URL/api/saved_objects/index-pattern/app-logs" \
    -H 'osd-xsrf: true' -H 'Content-Type: application/json' \
    -d '{"attributes":{"title":"app-logs-*","timeFieldName":"@timestamp"}}' || true
  echo
fi

echo "Bootstrap complete."
