# Log source onboarding checklist

A generic checklist for adding a new log source to OpenSearch with Fluent Bit. Say each step out loud before doing it. Never put passwords in this page, in tickets or in chat.

`setup/onboard-source.sh` automates steps 1 to 4 for the lab.

## 0. Before you start

- [ ] Request in hand: index names (dev and prod), host list, sample log.
- [ ] Names decided and double-checked:
  - data stream `<env>_<source>`
  - user `<source>-<env>-fluentbit`
  - role `fluentbit_<source>_<env>`
- [ ] Repo up to date (`git pull`). Kubernetes context checked if you use kubectl.
- [ ] A teammate on the call for the first few runs.

## 1. ISM policy (Dashboards: Index Management > State management policies)

- [ ] Name = data stream name. Description states retention (for example dev 14 days, prod 90 days).
- [ ] ISM template pattern = data stream name, so the policy auto-attaches.
- [ ] States: `current` (rollover 24h / 200M docs / 50GB, retry 10) > `retain` (force merge to 1 segment, retry 10) > `delete` (retry 10).
- [ ] Transitions: `current` to `retain` with no condition; `retain` to `delete` at minimum rollover age (14d or 90d).
- [ ] Optional: error notification to the admins' channel, with the index-name placeholder in the message.
- [ ] Do this BEFORE creating the data stream.

## 2. Data stream template

- [ ] Type data streams. Template name and index pattern = data stream name. Time field `@timestamp`.

## 3. Data stream

- [ ] Create it. Open the backing index and confirm the right ISM policy is attached (dev policy on dev, prod on prod).

## 4. Index pattern (Dashboards Management)

- [ ] One per data stream, no wildcard. Check the time field. Confirm it shows in Discover.

## 5. Security config

- [ ] Internal user per source and environment, with a generated password stored in the approved secret store (not in notes). Bcrypt hash generated and pasted in.
- [ ] Role: copy an existing Fluent Bit role, change the index pattern only (write-only access).
- [ ] Role mapping: copy an existing one, match role and user names.
- [ ] Commit the config file.

Examples: `docs/security-templates.md`.

## 6. Fluent Bit config

- [ ] Search the host names to see whether the host is shared with other configs.
- [ ] Shared host: add parser, TCP or tail input and output to EVERY config on that host.
- [ ] Dedicated host: small file with service, parsers, input and outputs.
- [ ] Parser matches the sample log (time key and format). Input tag matches the output `Match`. Output user and index are correct.
- [ ] Add the hosts to your server inventory. Leave personal machines out.
- [ ] Commit everything.

## 7. Apply security config

- [ ] Pull the repo, enter your tooling environment, set secret-store address and token.
- [ ] Run the OpenSearch deployment playbook. If fact gathering times out, cancel and rerun.
- [ ] Watch the security-config update job start and complete (a few minutes).

## 8. Deploy Fluent Bit

- [ ] Only after the security job completes.
- [ ] Install on new machines; configure (config update) on machines that already have it.

## 9. Verify and close

- [ ] Logs appear in Discover for the new index pattern.
- [ ] Tell the requester it's done and update the runbook.

## Open questions to confirm with your team

- Which host runs the deployment, and how to get the secret-store token.
- Where ISM policy JSONs are backed up.
- Where ingest passwords are stored long term.
- Who confirms the TCP port with the application team.
