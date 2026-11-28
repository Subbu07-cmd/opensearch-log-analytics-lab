# Security templates (write-only Fluent Bit user)

The lab runs with the security plugin disabled, so these are reference templates only. They match step 5 of `onboarding-checklist.md`. Apply them to a secured cluster through the Security REST API (replace `<env>` and `<source>`, use your own admin credentials, never commit passwords).

## Role `fluentbit_<source>_<env>`: write-only to one data stream

```json
PUT _plugins/_security/api/roles/fluentbit_<source>_<env>
{
  "cluster_permissions": ["cluster_monitor", "indices:data/write/bulk"],
  "index_permissions": [
    {
      "index_patterns": ["<env>_<source>"],
      "allowed_actions": [
        "create_index",
        "indices:admin/mapping/put",
        "indices:data/write/bulk*",
        "indices:data/write/index",
        "indices:data/write/create"
      ]
    }
  ]
}
```

## User `<source>-<env>-fluentbit`

Generate a strong password, store it in your approved secret store, and send only its hash.

```json
PUT _plugins/_security/api/internalusers/<source>-<env>-fluentbit
{
  "password": "<set from the secret store, never paste into notes>"
}
```

## Role mapping

```json
PUT _plugins/_security/api/rolesmapping/fluentbit_<source>_<env>
{
  "users": ["<source>-<env>-fluentbit"]
}
```

## Fluent Bit output with security on

```
[OUTPUT]
    Name                opensearch
    Match               <source>.<env>
    Host                <opensearch host>
    Port                9200
    HTTP_User           <source>-<env>-fluentbit
    HTTP_Passwd         ${FLUENTBIT_PASSWORD}
    tls                 On
    Index               <env>_<source>
    Suppress_Type_Name  On
    Write_Operation     create
```

Pass the password to Fluent Bit as an environment variable from your secret store.
