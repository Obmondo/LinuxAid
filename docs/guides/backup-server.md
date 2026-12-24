# Backup server

Backups leave a server in two steps:

1. Every server that makes backups **pushes** them to a backup server. For now these are the postgres dumps of `common::backup::db::pgsql`.
2. The backup server copies them **offsite**. The other servers do not know the offsite storage or its key.

An hourly job on the backup server (`obmondo-backup-server`) does the rest:

- creates a bucket for each server, and a key that can only add files to that bucket
- compares every new backup with its checksums before it goes offsite
- removes old backups, here and offsite

A hacked server can neither read nor delete the backups it pushed earlier. It can overwrite them, but the bucket keeps the old versions, and a backup that is already offsite is never copied again.

## Set up the backup server

Needs `role::storage::rustfs`, and `expose` or a VPN so that the other servers can reach it.

```yaml
common::backup::enable: true
common::backup::server::enable: true
common::backup::server::retention: 30
common::backup::server::clients:
  db01:                                # name of the bucket
    access_key_id: db01
    secret_access_key: ENC[PKCS7,...]  # at least 8 characters

common::backup::offsite::enable: true
common::backup::offsite::endpoint: https://offsite.example.net
common::backup::offsite::bucket: s3://example-backups/
common::backup::offsite::access_key_id: example
common::backup::offsite::secret_access_key: ENC[PKCS7,...]
common::backup::offsite::retention: 90
```

The offsite bucket has to exist. Its key needs to list and add files, and also to delete files and versions unless `retention` is 0. With `retention: 0` nothing is removed offsite, and a hacked backup server cannot remove anything there either if its key cannot delete.

`common::backup::server::work_dir` needs room for the biggest single backup, which is stored there while it is checked and copied.

Without `common::backup::offsite::enable` everything else works, but all backups are lost together with the backup server.

## Set up a server that pushes

```yaml
common::backup::push::enable: true
common::backup::push::endpoint: https://backup.example.com
common::backup::push::bucket: s3://db01/
common::backup::push::access_key_id: db01
common::backup::push::secret_access_key: ENC[PKCS7,...]
```

The key works after the next run of the job on the backup server. To not wait for it: `systemctl start obmondo-backup-server.service`.

## What is removed when

- A backup older than `retention` days is removed, counted from when it arrived.
- The newest 3 (`common::backup::server::keep`) of each server always stay.
- A backup that is not offsite yet stays on the backup server, until it is older than the offsite retention.
- A server that is taken out of `clients` loses its key. Its backups stay until somebody removes the bucket and the files offsite.

## Alerts

| Alert | On | Meaning |
|---|---|---|
| `monitor::system::backup::db` | database server | a dump failed or is too old |
| `monitor::system::backup::push` | database server | nothing reached the backup server for 28 hours |
| `monitor::system::backup::offsite` | backup server | nothing of a server went offsite for 28 hours |
| `monitor::system::service::down` | both | a run failed, see `journalctl -u pgsql-backup-push` or `journalctl -u obmondo-backup-server` |

"was not copied offsite: the checksum of ... does not match" means that a backup is damaged or was changed after it was made. The job keeps failing until the backup is removed from the bucket. Find out why it happened first.

## Restore

On the backup server, or with the offsite endpoint and key. The key of the server that pushed cannot read.

```bash
export AWS_ACCESS_KEY_ID=... AWS_SECRET_ACCESS_KEY=... AWS_DEFAULT_REGION=us-east-1
aws() { /opt/obmondo/bin/obmondo-aws --endpoint-url http://127.0.0.1:9000 "$@"; }

aws s3 ls s3://db01/                          # offsite: s3://example-backups/db01/
aws s3 cp --recursive s3://db01/pgsql-db01-261224-0300/ restore/
cd restore && sha256sum -c SHA256SUMS

xz -dc db01-261224-0300-globals.sqlc.xz | psql -U postgres     # users, on a new server only
createdb -U postgres shop
xz -dc db01-261224-0300-shop.sqlc.xz | pg_restore -U postgres -d shop
```
