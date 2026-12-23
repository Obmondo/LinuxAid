# Backup status for LinuxAid servers (design draft)

Status: rough draft for discussion. Nothing here is built yet.

## The question

For every LinuxAid server we want to answer, without logging in:

1. Which databases run on this server?
2. Is each of them backed up by us?
3. Is the newest backup recent enough (within its RPO), not empty, and stored somewhere other than the server itself?
4. Is the backup authentic, meaning complete and unchanged since it was written?

Anything we cannot answer "yes" to is a risk the customer should see, accept or ask us to fix.

This builds on the services overview (obmondo-api-go `docs/server/design-flow-services-overview.md`) and reuses its data path: named osquery queries in the `obmondo_osquery` fact, the catalog in PuppetDB for what LinuxAid manages, kubeaid-agent to carry both to the api, and classing in the api. No new transport, no command run by linuxaid-cli.

## What we have today

| Piece | What it does | Gap |
|---|---|---|
| `common::backup::db::pgsql` | Daily cron runs `pg-dump-backup.sh`: `pg_dump \| xz` of every database into a local `dump_dir`, deletes files older than `backup_retention` days. | No metrics, so nobody knows if it runs. Dumps stay on the same disk as the database. The script has no `pipefail`, so a failed `pg_dump` still leaves a small `.xz` file and the cron exits 0. |
| `common::backup::db::mysql` (mysqldump, xtrabackup, mysqlbackup) | Local MySQL/MariaDB dumps. | Same: no metrics, local only. |
| `common::monitor::exporter::filestat` + `monitor::system::backup::status` rule | Some hosts point filestat at their dump dir with per-database file patterns, and prometheus-linuxaid has a `monitor::system::backup::status` rule on `file_stat_modif_time_seconds`. | No LinuxAid class exports the `monitor::system::backup::status` alert id, so its `obmondo_monitoring` gate never matches and the rule cannot fire. Its expression also compares a per-host count with a count over all hosts. On the hosts checked, the exporter reports `file_glob_match_number 0` for every pattern while the dumps it should match are there, so there is no `file_stat_modif_time_seconds` at all. The zero-byte rule has the same gate problem: it waits for `monitor::system::file::size`, the class exports `monitor::system::file_size::size`. |
| `common::backup::offsite_upload` | Uploader shared by the gitea and mailcow backups: a set with `SHA256SUMS` and a `.complete` marker, rotation, `offsite_backup_*` textfile metrics, alert in `monitor::system::backup`. | Not used for databases. |
| `obmondo_osquery` fact, `listening_services` query | Every listener with its process, unit, container and compose project. | Already shows a running postgres or mysqld, but nothing reads it for backups. |
| kubeaid-agent | Sends the listed facts and the catalog's `Service`/`Docker_compose` resources from PuppetDB to `/webhook/puppet/facts`. Also forwards the backup exporter's results to `PUT /v1/cluster/backups`. | Backup results are per Kubernetes cluster only. |
| Databases LinuxAid does not manage | Postgres in docker, bundled with an application, or dumped by a customer's own crontab (often overwriting one file, so one day of retention, and local only). | We do not know they exist. |
| Risk table | Requested for the api: a risk has a `verified` flag (staff confirm it before the customer sees it) and an `accepted by customer` flag. | Not built yet. |

## Proposed architecture

```mermaid
%%{init: {'theme': 'neutral'}}%%
flowchart LR
    subgraph HOST["LinuxAid server"]
        DB[("postgres / mysql<br/>managed or not")]
        DUMP["db backup script<br/>pipefail + dump check"]
        DIR["dump_dir"]
        UP["obmondo-offsite-upload<br/>SHA256SUMS + .complete"]
        TXT["textfile metrics<br/>linuxaid_db_backup_*"]
        OSQ["obmondo_osquery<br/>listening_services<br/>+ db_backups (file table)"]
        DB --> DUMP --> DIR
        DUMP --> TXT
        DIR --> UP --> TXT
        DB -.listener.-> OSQ
        DIR -.files.-> OSQ
    end

    PDB[("PuppetDB<br/>factset + catalog")]
    KA["kubeaid-agent"]
    BS[("backup server<br/>S3")]
    S3[("offsite S3")]
    BE["backup-exporter<br/>linuxaid collector"]
    PROM["Prometheus<br/>host alerts"]
    API["obmondo-api<br/>classes each database"]
    RISK[("risk table<br/>verified / accepted")]
    UI["ObmondoUI"]

    OSQ --> PDB
    PDB -->|"facts + catalog<br/>(backup classes, params)"| KA
    KA -->|"/webhook/puppet/facts"| API
    UP -->|"push"| BS
    BS -->|"offsite copy"| S3
    BS --> BE
    S3 -.->|"where it has access"| BE
    BE -->|"via kubeaid-agent<br/>PUT backups"| API
    TXT --> PROM
    API --> RISK --> UI
    API --> UI
```

### 1. Which databases run here: no new fact

The `listening_services` rows already name the process, unit and container of every listener. The api picks out database engines from them (process `postgres`, `mysqld`, `mariadbd`, `mongod`; units like `postgresql@16-main`; containers whose name or compose project says so). If container names are not enough, add the image to the query. Listing the databases inside an instance needs a login, which osquery cannot do; the dump files (step 3) give the database names of the ones we back up, which is enough to start.

### 2. Is it backed up by us: from the catalog

kubeaid-agent already reads `Service` and `Docker_compose` resources from PuppetDB. It also reads the `Class` resources `Common::Backup::Db::Pgsql` and `Common::Backup::Db::Mysql` (and later others), whose parameters give `enable`, `dump_dir`, `backup_hour` and `backup_retention`. It reads the push and offsite classes from step 4 the same way. A database engine found in step 1 on a server without an enabled backup class is "not backed up by us".

### 3. Is it recent and not empty: a `db_backups` query

`common::backup::db::pgsql` adds a named query to `obmondo_osquery` that reads the `file` table under its own `dump_dir`: file name, size and mtime of the newest dumps, sorted and capped like every other query. The dump name carries the database (`<host>-<date>-<db>.sqlc.xz`), so the api gets, per database, the age and size of the newest dump. One openvox run behind is fine for a daily backup.

The script itself gets fixed first: `set -o pipefail`, and a dump only counts once `xz -t` and `pg_restore --list` pass, so a broken dump is removed instead of looking like a backup. It also writes textfile metrics per database (`linuxaid_db_backup_last_success_timestamp_seconds`, `_last_size_bytes`, `_last_run_success`), same pattern as `offsite_backup_*`, so Prometheus can alert within hours rather than waiting for the api.

### 4. Off the host and offsite: two separate steps

A backup leaves the server in two steps, each with its own config and its own risk when it is missing.

| Step | Configured on | What it does | Risk when missing |
|---|---|---|---|
| Push | every server that makes dumps | copies the checked dumps to a backup server | `local_only`: the backup is lost together with the server |
| Offsite | the backup server only | copies everything it holds to another location | `no_offsite`: all backups are lost together with the site |

Servers that make dumps never push offsite themselves and hold no offsite credentials. Offsite access is set up in one place, and a compromised server cannot touch the offsite copy.

Proposed hiera (names open for discussion):

```yaml
# on a server that makes dumps
common::backup::push::endpoint: https://backup.example.com
common::backup::push::bucket: s3://db01/

# on the backup server
common::backup::offsite::endpoint: https://offsite.example.net
common::backup::offsite::bucket: s3://example-backups/
```

**Push.** The dump script hands each good run to `obmondo-offsite-upload`, which already writes `SHA256SUMS` and a `.complete` marker and works with any S3 endpoint. The backup server runs `role::storage::rustfs`. Each server gets its own bucket and a key that can only add files, not read, overwrite or delete them, so a compromised server cannot destroy its older backups. The uploader does not work that way today: it checks the stored size and deletes old sets itself. Both have to move to the backup server. The uploader runs aws-cli in docker, so database servers without docker need another way to run it.

**Offsite.** A timer on the backup server copies complete sets to the offsite target, keeps its own retention there and writes the same kind of metrics.

**Check.** The `linuxaid` collector in backup-exporter, in the kubeaid-backup-exporter sub-chart of the kubeaid-agent next to the PuppetDB, lists the sets per certname and checks the newest one: `.complete` present, `SHA256SUMS` covering every file, size not far below the previous set. It does this on the backup server and, where it has access, on the offsite target. Optionally, once a week, it downloads the newest dump and checks the checksum and `pg_restore --list`. Results go out the way KubeAid backups already do, through kubeaid-agent to the api.

**Own backup system.** Some sites back up the servers with a system we do not run. There the push or offsite step is marked as handled externally, with a note saying by what. We cannot check that copy, so it is shown as "not verified by us" and not as backed up.

#### Risks

- `local_only` is raised per server, `no_offsite` once per backup server, listing the servers that depend on it. Fixing the backup server clears it for all of them.
- Staff verify the risk, then the customer accepts it or asks for a fix. An accepted risk stays visible as accepted.
- Both come from config alone, so they can be reported before the push and offsite steps exist. That makes them the first part to build. Until a server is configured or marked as handled externally it counts as `local_only`, so expect wrong ones at first and verify each before it is shown.
- The customer never sees an unverified risk. Until the risk table is there, these states are visible to staff only and not part of the backup report the customer can open.
- These are rows in the one risk table that also holds the other kinds (unmanaged open ports, missing firewall rules), not a separate backup list. The row needs a kind, so the names here have to be agreed with whoever builds the table.

### 5. Classing and risks in the api

Per database the api decides one state, like the services overview does for listeners:

| state | meaning |
|---|---|
| `backed_up` | backup class on, newest dump within RPO, pushed to a backup server that has a complete offsite set |
| `local_only` | backup class on and recent, but no push to a backup server |
| `no_offsite` | pushed to a backup server, but that server has no offsite target |
| `external` | push or offsite handled by a system we do not run, not verified by us |
| `stale` | newest dump older than the RPO, or empty |
| `suspicious` | incomplete set on the backup server or offsite, checksum mismatch, or size dropped sharply |
| `not_backed_up` | database engine runs, no LinuxAid backup class covers it |

Every state except `backed_up` becomes an unverified risk (one per certname + database + state, so reruns do not duplicate; `local_only` is one per server and `no_offsite` one per backup server). Staff verify it before the customer sees it; the customer accepts it or asks us to fix it. When the gap closes the risk is resolved.

## Phases

1. Fix `pg-dump-backup.sh` (pipefail, dump check) and add the textfile metrics. Either fix the existing `monitor::system::backup::status` rule (export its alert id, per-host expression) or replace it with a rule on the new metrics. Gives visibility in Prometheus right away.
2. `db_backups` osquery query from the backup classes, backup `Class` resources in kubeaid-agent's catalog read, classing in the api next to the services overview.
3. `local_only` and `no_offsite` from the config, visible to staff only.
4. Push from the servers to the backup server.
5. Offsite copy from the backup server.
6. `linuxaid` collector in backup-exporter (`.complete`, checksums, size).
7. Risks into the shared risk table once it exists, shown to the customer after staff verify them.
8. Same for MySQL/MariaDB, then MongoDB.

## Open questions

- Services overview or its own read: its own read that shares the ingest. The services overview already stores the whole `obmondo_osquery` value per server, so a `db_backups` query is stored with no api change; only its decoder needs one more field. Its classing does not fit backups: entries are listeners with four fixed classes, and the whole server reads `not_supported` on cgroup v1 or `not_reported` without a catalog, which would hide backups that need neither. The read returns the existing `BackupReport` shape under the server's certname (see the next point). Still open: the `catalog_services` part only carries `Service` and `Docker_compose` without parameters, so the backup classes and their `dump_dir` and retention come either from an extra kubeaid-agent part or from the server's hiera, as the api's roles cron already reads it.
- `PUT /v1/cluster/backups` cannot carry LinuxAid servers as it is: the certname comes from the caller's client certificate, every PUT replaces the whole report, and it is cached for 24h under `Backups:v3:<certname>`. kubeaid-agent can only report for its own cluster. Proposal: the facts worker in the api builds the same `BackupReport` for each server and writes it under the server's certname, so `GET .../certname/<server>/backups` and the UI work unchanged. A server could also PUT for itself with its puppet certificate, but that means a command on the host doing the collection, which we do not want. Agree?
- Gitea and mailcow backups push straight offsite from the host. Move them to the two steps as well, or leave them?
- Who runs the backup server at a site that has none, and do we offer our own as the offsite target?
- Databases we do not manage (docker, app bundled, customer crontab): decided, we do not back them up. They are reported as a risk, and the fix is to replace them with a database we manage and then back that one up.
- RPO: one per engine, not per database. One cron per engine class dumps every database at `backup_hour`, so a database cannot have its own schedule, and backup-exporter also has one `max_rpo` per engine. Add a `max_rpo` parameter to each `common::backup::db::*` class, default `26h` like backup-exporter, overridable per server in hiera. The host alert and the api both read it.
- Is "restore never tested" a risk of its own? With only checksums and `pg_restore --list` it would be true for every database.
- Restore test: decided, start with the simplest. Checksums plus `pg_restore --list` for now; a real restore into a throwaway instance can come later.
