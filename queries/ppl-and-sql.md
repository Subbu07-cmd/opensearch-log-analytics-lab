# PPL and SQL examples

Run them in Dashboards (Query Workbench) or with curl.

## PPL

```bash
curl -s -X POST localhost:9200/_plugins/_ppl -H 'Content-Type: application/json' -d '{
  "query": "source=app-logs-* | where level = '\''error'\'' | stats count() by service | sort - count()"
}'
```

More:

```
source=app-logs-* | stats avg(latency_ms), max(latency_ms) by endpoint
source=app-logs-* | where status_code >= 500 | fields @timestamp, service, endpoint, message | head 20
```

## SQL

```bash
curl -s -X POST localhost:9200/_plugins/_sql -H 'Content-Type: application/json' -d '{
  "query": "SELECT service, COUNT(*) AS errors FROM app-logs-* WHERE level = '\''error'\'' GROUP BY service ORDER BY errors DESC"
}'
```
