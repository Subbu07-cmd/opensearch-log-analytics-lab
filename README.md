# OpenSearch Log Analytics Lab

![checks](https://github.com/Subbu07-cmd/opensearch-log-analytics-lab/actions/workflows/checks.yml/badge.svg)

A hands-on local lab that practises the real log-onboarding flow: Fluent Bit ships application logs into OpenSearch data streams, governed by ISM rollover policies, with ingest pipelines, alerting, aggregations, PPL/SQL and Dashboards.

> **Status:** tested end to end on Docker Desktop for Mac (Apple Silicon) with Docker Compose v2: both data streams fill, the ISM policy attaches to each backing index, the ingest pipeline enriches documents and the example aggregations return results.

## Data flow

```
generator -> /logs/webapp-{dev,prod}.log -> Fluent Bit -> data streams dev_webapp, prod_webapp
```

Naming convention: data stream `<env>_<source>`, with an ISM policy of the same name.

## Quick start

Requirements: Docker with Compose v2, about 2 GB free RAM. On Linux you may need `sudo sysctl -w vm.max_map_count=262144`.

```bash
make up          # OpenSearch, Dashboards, bootstrap job, log generator, Fluent Bit
make health      # cluster should be green or yellow
make explain     # ISM policy attached to the backing indices
```

Open Dashboards at http://localhost:5601 and pick the `dev_webapp` or `prod_webapp` index pattern in Discover.

## Screenshots

Discover on the `prod_webapp` data stream, with the pipeline-added fields (`latency_bucket`, `event_ingested`):

![Discover on prod_webapp](docs/images/discover.png)

The ISM policy for the same stream (rollover, retain, delete, 90-day retention):

![ISM policy prod_webapp](docs/images/ism-policy.png)

## Onboard another source (the real flow, in miniature)

```bash
make onboard ENV=dev SOURCE=billing RETAIN=14d
```

This follows `docs/onboarding-checklist.md`: ISM policy first, then the data stream template, then the data stream, then verification and the Dashboards index pattern. Add a matching input and output in `fluent-bit/fluent-bit.conf` to ship logs to it.

## What is in the repo

| Path | Purpose |
|---|---|
| `setup/onboard-source.sh` | Onboards one source: ISM policy, template, data stream, verify, index pattern |
| `setup/03-ism-policy.json` | ISM template: `current` (rollover 24h / 200M docs / 50GB) > `retain` (force merge) > `delete` after the retention age |
| `setup/02-index-template.json` | Data stream template with mappings and a default ingest pipeline |
| `setup/01-ingest-pipeline.json` | Ingest pipeline: lowercase level, painless latency bucket, ingest timestamp, failure handler |
| `setup/04-alert-monitor.json` | Query-level alert: more than 50 errors in 5 minutes across the `*_webapp` streams |
| `setup/bootstrap.sh` | Runs the pipeline, onboards `dev_webapp` (14d) and `prod_webapp` (90d), creates the alert |
| `fluent-bit/` | Tail inputs, JSON parser, OpenSearch outputs with `Write_Operation create` |
| `generator/generate_logs.py` | Writes JSON log lines to files, with periodic checkout error bursts |
| `queries/*.json` | Aggregations: errors by service, p50/p95/p99 latency, error rate per minute, slow requests |
| `queries/ppl-and-sql.md` | PPL and SQL equivalents |
| `docs/onboarding-checklist.md` | Generic step-by-step onboarding checklist |
| `docs/security-templates.md` | Write-only Fluent Bit role, user and mapping templates (reference only) |

## Exercises

1. `make queries` and read each result against its JSON file.
2. Break the Fluent Bit parser time format on purpose and see what happens to `@timestamp`.
3. Onboard a second source with `make onboard` and wire a Fluent Bit input and output to it.
4. Watch the ISM state with `make explain`. Lower the rollover age in a policy copy to see a rollover happen quickly.
5. Check the alert monitor (Alerting plugin). Every 10 minutes the generator bursts checkout errors; add a notification channel and wire it to the trigger.
6. Break the pipeline on purpose and find the `pipeline_error` field in the result.
7. Read `docs/security-templates.md`, enable the security plugin in a copy of the compose file, and ship with a write-only user.
8. Take a snapshot to a local fs repository and restore it.

## Notes

- Security is disabled for simplicity. Do not expose ports 9200/5601 beyond localhost.
- ISM `error_notification` is left out because it needs a notification channel. Add one in Dashboards, then reference it in the policy.
- Updating an existing ISM policy through the API requires its `seq_no` and `primary_term`; `make clean` and re-up is the easy path in the lab.
- Change the rate with `DOCS_PER_SECOND` in `docker-compose.yml`. Reset everything with `make clean`.
