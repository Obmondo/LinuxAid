# Custom Puppet Fact: `obmondo_osquery`

## Overview

`obmondo_osquery` runs a list of named [osquery](https://osquery.io) queries on every Puppet run and returns their rows. By default it reports which services listen on which ports, and how many SSH sessions each user has.

## Turn it on

It is off by default. Turn it on in hiera:

```yaml
common::monitor::osquery::enable: true
```

On Debian and RedHat family servers, `common::monitor::osquery` then installs the `osquery` package from the Obmondo repository, keeps the `osqueryd` service stopped and disabled (the fact only uses the `osqueryi` shell) and writes the queries to `/etc/obmondo/osquery/queries.json`. Other systems are skipped. The fact shows up from the next Puppet run.

These resources follow `common::monitor::noop_value`, so they also apply on servers with a subscription that run in noop. Any other server in noop also needs `common::monitor::osquery::noop_value: false`.

## What the fact returns

One entry per query:

```json
{
  "listening_services": {
    "status": "ok",
    "rows": [
      { "address": "0.0.0.0", "cgroup_path": "/system.slice/ssh.service", "family": "2",
        "name": "sshd", "path": "/usr/sbin/sshd", "port": "22", "protocol": "6" }
    ],
    "truncated": false
  },
  "ssh_sessions": { "status": "error", "error": "timed out after 10s", "rows": [], "truncated": false }
}
```

- `status` is `ok` or `error`. `error` is one short line, and is only there when the query failed.
- `rows` are sorted and cut at `max_rows`. `truncated` is `true` when rows were cut.
- `cmdline`, `environment` and `env` columns are always dropped.
- The fact is absent when the query file or `osqueryi` is missing. It is `{ "error": "..." }` when the query file can't be read.

## Default queries

- `listening_services`: listening TCP and UDP ports, with the name, path and cgroup of the process behind each one.
- `ssh_sessions`: SSH sessions per user. scp, sftp and command sessions count. Root sessions don't, and neither do connections that haven't logged in yet, which run as the `sshd` user.

The SQL is in `modules/enableit/common/data/common.yaml`.

## Add a query

```yaml
common::monitor::osquery::queries:
  kernel_modules:
    sql: SELECT name FROM kernel_modules ORDER BY name
    timeout: 5      # seconds, default 10, at most 60
    max_rows: 200   # default 500, at most 5000
```

Your queries are merged with the default ones by name. A query with the name of a default replaces it, and `<name>: ~` drops it.

Rules for a query:

- Never select `cmdline` or `environment`. They can hold passwords and tokens, and every fact ends up in PuppetDB.
- Keep the output stable: no pids, counters or times. Otherwise the fact changes on every run.
- Mind the row cap. Every run sends all the rows to PuppetDB.
- Keep it fast. It runs on every Puppet run.
