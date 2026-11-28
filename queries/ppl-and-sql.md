# PPL and SQL examples

Run them in Dashboards (Query Workbench) or with curl. The data streams are `dev_webapp` and `prod_webapp`.

## PPL

```bash
curl -s -X POST localhost:9200/_plugins/_ppl -H 'Content-Type: application/json' -d '{
  "query": "source=prod_webapp | where level = '\''error'\'' | stats count() by service | sort - count()"
}'
```

More:

```
source=prod_webapp | stats avg(latency_ms), max(latency_ms) by endpoint
source=prod_webapp | where status_code >= 500 | fields @timestamp, service, endpoint, message | head 20
```

## SQL

```bash
curl -s -X POST localhost:9200/_plugins/_sql -H 'Content-Type: application/json' -d '{
  "query": "SELECT service, COUNT(*) AS errors FROM prod_webapp WHERE level = '\''error'\'' GROUP BY service ORDER BY errors DESC"
}'
```
