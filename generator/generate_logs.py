#!/usr/bin/env python3
"""Synthetic application log generator for the OpenSearch lab (stdlib only).

Env vars:
  OS_URL              OpenSearch URL              (default http://localhost:9200)
  DOCS_PER_SECOND     steady-state rate           (default 20)
  BACKFILL_MINUTES    history to load at start    (default 60)
  ERROR_SPIKES        periodic error bursts       (default true)
"""
import json
import os
import random
import sys
import time
import urllib.request
import urllib.error
from datetime import datetime, timedelta, timezone

OS_URL = os.environ.get("OS_URL", "http://localhost:9200").rstrip("/")
RATE = int(os.environ.get("DOCS_PER_SECOND", "20"))
BACKFILL = int(os.environ.get("BACKFILL_MINUTES", "60"))
SPIKES = os.environ.get("ERROR_SPIKES", "true").lower() == "true"

SERVICES = {
    "checkout":  ["/cart", "/pay", "/order"],
    "auth":      ["/login", "/logout", "/token"],
    "catalog":   ["/items", "/search", "/items/{id}"],
    "shipping":  ["/rates", "/track", "/label"],
}
HOSTS = [f"node-{i:02d}" for i in range(1, 6)]
METHODS = ["GET", "GET", "GET", "POST", "PUT", "DELETE"]
ERR_MSGS = [
    "upstream timeout", "database connection refused", "null pointer in handler",
    "payment gateway 502", "cache miss storm", "token validation failed",
]


def make_doc(ts, spike=False):
    service = random.choice(list(SERVICES))
    err_p = 0.45 if (spike and service == "checkout") else 0.04
    r = random.random()
    if r < err_p:
        level, status = "ERROR", random.choice([500, 502, 503, 504])
    elif r < err_p + 0.08:
        level, status = "WARN", random.choice([400, 404, 429])
    else:
        level, status = "INFO", 200
    latency = random.lognormvariate(4.6, 0.8)
    if level == "ERROR":
        latency *= 3
    msg = random.choice(ERR_MSGS) if level == "ERROR" else f"request handled status={status}"
    return {
        "ts": ts.strftime("%Y-%m-%dT%H:%M:%S.") + f"{ts.microsecond // 1000:03d}Z",
        "service": service,
        "level": level,
        "host": random.choice(HOSTS),
        "endpoint": random.choice(SERVICES[service]),
        "method": random.choice(METHODS),
        "status_code": status,
        "latency_ms": round(latency, 1),
        "trace_id": "%032x" % random.getrandbits(128),
        "user_id": f"u{random.randint(1, 500):04d}",
        "message": msg,
    }


def bulk(docs):
    lines = []
    for d in docs:
        day = d["ts"][:10]
        lines.append(json.dumps({"index": {"_index": f"app-logs-{day}"}}))
        lines.append(json.dumps(d))
    body = ("\n".join(lines) + "\n").encode()
    req = urllib.request.Request(
        OS_URL + "/_bulk", data=body, method="POST",
        headers={"Content-Type": "application/x-ndjson"},
    )
    with urllib.request.urlopen(req, timeout=30) as resp:
        out = json.loads(resp.read())
    if out.get("errors"):
        bad = [i for i in out["items"] if i["index"].get("error")]
        print(f"bulk: {len(bad)} item errors, e.g. {bad[0]['index']['error']}", file=sys.stderr)


def wait_ready():
    for _ in range(60):
        try:
            urllib.request.urlopen(OS_URL + "/_cluster/health", timeout=5)
            return
        except (urllib.error.URLError, OSError):
            time.sleep(5)
    sys.exit("OpenSearch not reachable")


def backfill():
    if BACKFILL <= 0:
        return
    now = datetime.now(timezone.utc)
    total = BACKFILL * 60 * max(RATE // 4, 1)
    print(f"Backfilling {total} docs over {BACKFILL} minutes ...", flush=True)
    batch = []
    for _ in range(total):
        ts = now - timedelta(seconds=random.uniform(0, BACKFILL * 60))
        batch.append(make_doc(ts))
        if len(batch) >= 1000:
            bulk(batch)
            batch = []
    if batch:
        bulk(batch)


def main():
    wait_ready()
    backfill()
    print(f"Streaming ~{RATE} docs/s. Ctrl+C to stop.", flush=True)
    tick = 0
    while True:
        tick += 1
        # Every 10 minutes, a 2-minute checkout error burst (drives the alert monitor).
        spike = SPIKES and (tick % 600) >= 480
        now = datetime.now(timezone.utc)
        try:
            bulk([make_doc(now, spike) for _ in range(RATE)])
        except (urllib.error.URLError, OSError) as exc:
            print(f"bulk failed: {exc}", file=sys.stderr)
        time.sleep(1)


if __name__ == "__main__":
    main()
