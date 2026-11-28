#!/usr/bin/env python3
"""Synthetic application log generator for the OpenSearch lab (stdlib only).

Writes JSON lines to log files, like a real app would. Fluent Bit tails the files
and ships them to OpenSearch data streams, so the generator never talks to OpenSearch.

Env vars:
  LOG_DIR             where to write files        (default ./logs)
  DOCS_PER_SECOND     steady-state rate, all envs (default 20)
  BACKFILL_MINUTES    history written at start    (default 60)
  ERROR_SPIKES        periodic checkout error bursts (default true)
"""
import json
import os
import random
import time
from datetime import datetime, timedelta, timezone

LOG_DIR = os.environ.get("LOG_DIR", "./logs")
RATE = int(os.environ.get("DOCS_PER_SECOND", "20"))
BACKFILL = int(os.environ.get("BACKFILL_MINUTES", "60"))
SPIKES = os.environ.get("ERROR_SPIKES", "true").lower() == "true"

# env -> share of traffic
ENVS = {"dev": 0.2, "prod": 0.8}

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


def pick_env():
    r = random.random()
    acc = 0.0
    for env, share in ENVS.items():
        acc += share
        if r < acc:
            return env
    return "prod"


def open_files():
    os.makedirs(LOG_DIR, exist_ok=True)
    return {env: open(os.path.join(LOG_DIR, f"webapp-{env}.log"), "a", buffering=1) for env in ENVS}


def backfill(files):
    if BACKFILL <= 0:
        return
    now = datetime.now(timezone.utc)
    total = BACKFILL * 60 * max(RATE // 4, 1)
    print(f"Backfilling {total} lines over {BACKFILL} minutes ...", flush=True)
    stamps = sorted(now - timedelta(seconds=random.uniform(0, BACKFILL * 60)) for _ in range(total))
    for ts in stamps:
        files[pick_env()].write(json.dumps(make_doc(ts)) + "\n")


def main():
    files = open_files()
    backfill(files)
    print(f"Streaming ~{RATE} lines/s into {LOG_DIR}. Ctrl+C to stop.", flush=True)
    tick = 0
    while True:
        tick += 1
        # Every 10 minutes, a 2-minute checkout error burst (drives the alert monitor).
        spike = SPIKES and (tick % 600) >= 480
        now = datetime.now(timezone.utc)
        for _ in range(RATE):
            files[pick_env()].write(json.dumps(make_doc(now, spike)) + "\n")
        time.sleep(1)


if __name__ == "__main__":
    main()
