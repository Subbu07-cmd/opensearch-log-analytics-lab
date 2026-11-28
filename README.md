# OpenSearch Log Analytics Lab

A hands-on local lab that covers the OpenSearch features a DevOps engineer uses day to day: ingest pipelines, index templates, index lifecycle (ISM), alerting, aggregations, PPL/SQL and Dashboards.

> **Status:** written without a running Docker daemon, so the stack has **not been run end to end**. JSON, YAML, Python and shell syntax were checked. If something fails on first start, check `docker compose logs` and fix the API call named in the error.

## Quick start

Requirements: Docker with Compose v2, about 2 GB free RAM. On Linux you may need `sudo sysctl -w vm.max_map_count=262144`.

```bash
make up          # OpenSearch, Dashboards, bootstrap job, log generator
make health      # cluster should be green or yellow
```

Open Dashboards at http://localhost:5601 and use the pre-created `app-logs-*` index pattern in Discover.

## What gets created

| File | OpenSearch feature |
|---|---|
| `setup/01-ingest-pipeline.json` | Ingest pipeline: date parsing, lowercase, painless latency bucket, ingest timestamp, failure handler |
| `setup/02-index-template.json` | Composable index template with mappings and a default pipeline |
| `setup/03-ism-policy.json` | ISM policy: hot, warm (force merge), delete after 7 days |
| `setup/04-alert-monitor.json` | Query-level alert: more than 50 errors in 5 minutes |
| `setup/bootstrap.sh` | Applies all of the above in order, safe to re-run |
| `generator/generate_logs.py` | Backfills 60 min of logs, then streams about 20 docs/s with periodic checkout error bursts |
| `queries/*.json` | Aggregations: errors by service, p50/p95/p99 latency, error rate per minute, slow requests |
| `queries/ppl-and-sql.md` | PPL and SQL equivalents |

## Exercises

1. `make queries` and read each result against its JSON file.
2. In Dashboards, build a line chart of `count()` split by `level` and a pie chart of errors by `service`.
3. Watch the monitor (Alerting plugin). Every 10 minutes the generator bursts checkout errors; add an email or webhook destination and wire it to the trigger.
4. Check the ISM policy: `GET _plugins/_ism/explain/app-logs-*`.
5. Break the pipeline on purpose (send a bad `ts`) and find the `pipeline_error` field in the result.
6. Add a `geoip` or `grok` processor and extend the template mapping.
7. Take a snapshot to a local fs repository and restore it.

## Notes

- Security is disabled for simplicity. Do not expose ports 9200/5601 beyond localhost.
- Change the rate with `DOCS_PER_SECOND` in `docker-compose.yml`.
- Updating an existing ISM policy through the API requires its `seq_no` and `primary_term`; `make clean` and re-up is the easy path in the lab.
- Reset everything with `make clean`.

## Layout

```
docker-compose.yml
Makefile
run-queries.sh
setup/        pipeline, template, ISM policy, monitor, bootstrap.sh
generator/    Dockerfile + generate_logs.py
queries/      aggregation JSON + PPL/SQL
```
