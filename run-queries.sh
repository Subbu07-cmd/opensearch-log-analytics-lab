#!/bin/sh
# Runs every JSON query in queries/ against app-logs-* and prints the results.
set -eu
OS_URL="${OS_URL:-http://localhost:9200}"
DIR="$(cd "$(dirname "$0")" && pwd)/queries"

for f in "$DIR"/*.json; do
  echo "=== $(basename "$f") ==="
  curl -fsS -X POST "$OS_URL/app-logs-*/_search?pretty" \
    -H 'Content-Type: application/json' --data-binary "@$f"
  echo
done
