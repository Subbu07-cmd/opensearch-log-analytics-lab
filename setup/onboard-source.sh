#!/bin/sh
# Onboards one log source, in the same order as docs/onboarding-checklist.md:
#   1. ISM policy   2. data stream template   3. data stream   4. verify   5. index pattern
#
# Usage:  sh setup/onboard-source.sh <env> <source> <retention>
# Example: sh setup/onboard-source.sh dev billing 14d
#
# Names follow the convention  data stream = <env>_<source>  (ISM policy has the same name).
# Safe to re-run: existing objects are skipped.

set -eu

if [ "$#" -ne 3 ]; then
  echo "usage: $0 <env> <source> <retention e.g. 14d>" >&2
  exit 2
fi

ENV_NAME="$1"; SOURCE="$2"; RETAIN="$3"
NAME="${ENV_NAME}_${SOURCE}"

OS_URL="${OS_URL:-http://localhost:9200}"
DASH_URL="${DASH_URL:-http://localhost:5601}"
DIR="$(cd "$(dirname "$0")" && pwd)"

echo "== Onboarding $NAME (retention $RETAIN) =="

# 1. ISM policy first, BEFORE the data stream exists, so it auto-attaches.
if curl -fsS -o /dev/null "$OS_URL/_plugins/_ism/policies/$NAME"; then
  echo "-> ISM policy $NAME exists, skipping"
else
  echo "-> ISM policy $NAME"
  sed -e "s|__NAME__|$NAME|g" \
      -e "s|__RETAIN__|$RETAIN|g" \
      -e "s|__DESC__|$ENV_NAME $SOURCE logs, retained $RETAIN after rollover|g" \
      "$DIR/03-ism-policy.json" \
    | curl -fsS -X PUT "$OS_URL/_plugins/_ism/policies/$NAME" \
        -H 'Content-Type: application/json' --data-binary @-
  echo
fi

# 2. Data stream template (name and index pattern = data stream name).
echo "-> data stream template $NAME"
sed -e "s|__NAME__|$NAME|g" "$DIR/02-index-template.json" \
  | curl -fsS -X PUT "$OS_URL/_index_template/$NAME" \
      -H 'Content-Type: application/json' --data-binary @-
echo

# 3. Data stream.
if curl -fsS -o /dev/null "$OS_URL/_data_stream/$NAME"; then
  echo "-> data stream $NAME exists, skipping"
else
  echo "-> data stream $NAME"
  curl -fsS -X PUT "$OS_URL/_data_stream/$NAME"
  echo
fi

# 4. Verify the right policy is attached to the backing index (ISM attaches within a minute).
echo "-> ISM attachment for $NAME (may show no policy for the first minute)"
curl -sS "$OS_URL/_plugins/_ism/explain/.ds-$NAME-000001" || true
echo

# 5. One index pattern per data stream, no wildcard (best effort).
if curl -fsS -o /dev/null "$DASH_URL/api/status"; then
  echo "-> Dashboards index pattern $NAME"
  curl -sS -X POST "$DASH_URL/api/saved_objects/index-pattern/$NAME" \
    -H 'osd-xsrf: true' -H 'Content-Type: application/json' \
    -d "{\"attributes\":{\"title\":\"$NAME\",\"timeFieldName\":\"@timestamp\"}}" || true
  echo
fi

echo "== $NAME done =="
