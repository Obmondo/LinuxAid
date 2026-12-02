# Slurm HPC Cluster Role (`role::computing::slurm`)

## Overview

The `role::computing::slurm` class deploys and manages a
[Slurm](https://slurm.schedmd.com/) workload manager cluster. A single
role covers every node type in the cluster; per-host Hiera toggles decide
which Slurm daemons run where:

| Daemon      | Toggle      | Purpose                                         | Port  |
|-------------|-------------|-------------------------------------------------|-------|
| `slurmctld` | `slurmctld` | Controller / scheduler (one per cluster)        | 6817  |
| `slurmdbd`  | `slurmdbd`  | Accounting database daemon (with local MariaDB) | 6819  |
| `slurmd`    | `slurmd`    | Compute node daemon (every worker)              | 6818  |

The role wraps the upstream [ULHPC/puppet-slurm](https://github.com/ULHPC/puppet-slurm)
module (vendored in `modules/upstream/slurm`) and adds LinuxAid-specific
behaviour on top.

## Included Components

- **Slurm packages**: `slurm`, plus `slurm-slurmctld`, `slurm-slurmdbd`
  and `slurm-slurmd` depending on the toggles. Versions are pinned with
  `apt::pin` (Debian/Ubuntu) or `yum::versionlock` (RHEL family) so the
  whole cluster stays on the same release.
- **Munge authentication**: Munge is installed and configured with a
  cluster-wide shared key.
- **JWT authentication (optional)**: Adds `AuthAltTypes=auth/jwt` when a
  `jwt_key` is provided (needed by `slurmrestd` / Slurm Web).
- **`slurm.conf` / `cgroup.conf`**: Generated from the `nodes` and
  `partitions` Hashes. `SelectType` is set automatically to `cons_tres`
  for Slurm >= 24.0.11 and `cons_res` for older versions.
- **Accounting database**: When `slurmdbd` is enabled, a local MariaDB/MySQL
  server is bootstrapped and tuned (`innodb_buffer_pool_size`,
  `innodb_log_file_size`).
- **Firewall**: Opens the Slurm ports on `interface`, restricted to
  `node_cidrs`, plus the srun / controller callback range on workers.
- **Log rotation**: `slurmd` logs in `/var/log/slurm/*.log` are rotated
  hourly (7 kept, max 1G).
- **Monitoring**:
  - Slurm < 25.11.1: the Obmondo slurm exporter runs on the controller.
  - Slurm >= 25.11.1: Prometheus scrapes Slurm's native
    `/metrics/<type>` endpoints on `slurmctld` directly.
  - Alerts: `job_failed`, `nodes_down`, `jobs_pending`, `node_drain`,
    `node_error`.
  - Version skew detection: every node publishes
    `slurm_node_version_info{version=...,cluster=<control_machine>}` so
    a controller/worker version mismatch can be alerted on.
- **Slurm Web (optional)**: [Rackslab Slurm-web](https://slurm-web.com/)
  agent + gateway with LDAP authentication, served behind HAProxy.

## Prerequisites

1. **Slurm packages in a reachable repository.** The role does *not*
   build Slurm and does not add a Slurm package repository; it installs
   `slurm`, `slurm-slurmctld`, `slurm-slurmdbd` and `slurm-slurmd` at the
   exact version given in `slurm_version`. Make sure packages with those
   names and that version are available to every node (Obmondo package
   repository, a customer mirror, or a distro/EPEL repository with
   matching package names).
2. **A shared Munge key.** Generate it once and store it encrypted in
   Hiera (see [Munge key](#munge-key)).
3. **Consistent UIDs/GIDs.** The role creates the `slurm` user/group with
   UID/GID `64030` and `munge` with `64031` on every node. Make sure
   these IDs are free.
4. **Hostname resolution.** Every node must resolve the controller, the
   accounting host and all compute node names used in `nodes`.
5. **Shared storage and user accounts are out of scope.** Home
   directories / scratch (NFS, Lustre, BeeGFS, ...) and user/group
   provisioning (LDAP/SSSD) must be handled separately; job users must
   exist with identical UIDs on the controller and all workers.

## Usage

Assign the role to every node in the cluster in
`agents/<certname>.yaml`:

```yaml
classes:
  - role::computing::slurm
```

Then put the cluster-wide settings in a shared Hiera level (for example
a per-cluster or per-customer file) and only the daemon toggles in each
node's own file.

### Important defaults

Some defaults are intentionally conservative and **must** be overridden:

| Parameter       | Default    | Note                                                                 |
|-----------------|------------|----------------------------------------------------------------------|
| `enable`        | `false`    | Nothing is installed until this is `true`.                           |
| `slurm_version` | `18.08.7`  | Legacy default. Always set the exact package version you deploy.     |
| `interface`     | *(unset)*  | Required. The NIC that Slurm traffic arrives on, e.g. `eth1`.        |
| `slurmd`        | `true`     | Every node is a worker unless you turn it off (e.g. on the controller). |
| `slurmctld`     | `false`    | Enable on the controller node only.                                  |
| `slurmdbd`      | `false`    | Enable on the accounting node only.                                  |

> Setting `enable: false` on a node that previously had Slurm **removes**
> the `slurm*` and `munge` packages.

## Example: controller + accounting + compute nodes

Cluster layout used below:

| Host                       | Role                                   |
|----------------------------|----------------------------------------|
| `hpc-ctl01.example.com`    | `slurmctld` + `slurmdbd` (no jobs)     |
| `hpc-node[01-04].example.com` | `slurmd` compute nodes              |

All nodes share the private network `10.20.0.0/24` on `eth1`.

### Shared cluster settings

Put these in a Hiera level that applies to every node in the cluster:

```yaml
role::computing::slurm::enable: true
role::computing::slurm::slurm_version: '24.11.1-1'   # exact package version available in your repo

# Network
role::computing::slurm::interface: 'eth1'
role::computing::slurm::node_cidrs:
  - '10.20.0.0/24'
role::computing::slurm::control_machine: 'hpc-ctl01'
role::computing::slurm::accounting_storage_host: 'hpc-ctl01'

# Authentication (encrypt with eyaml)
role::computing::slurm::munge_key: >
  ENC[PKCS7,...]

# Behaviour
role::computing::slurm::return_to_service: 2    # DOWN nodes come back automatically once healthy
role::computing::slurm::disable_root_jobs: true
role::computing::slurm::hwloc_enabled: false     # sets TaskAffinity in cgroup.conf

# Compute nodes: key = NodeName, value = rest of the NodeName line in slurm.conf
role::computing::slurm::nodes:
  'hpc-node[01-04]':
    comment: 'Standard compute nodes'
    content: 'CPUs=64 Sockets=2 CoresPerSocket=16 ThreadsPerCore=2 RealMemory=257000 State=UNKNOWN'

# Partitions
role::computing::slurm::partitions:
  batch:
    nodes: 'hpc-node[01-04]'
    default: true
    state: 'UP'
    maxtime: '3-00:00:00'
    defaulttime: '01:00:00'
  debug:
    nodes: 'hpc-node01'
    state: 'UP'
    maxtime: '00:30:00'
```

Tip: run `slurmd -C` on a compute node to print the exact
`CPUs=... RealMemory=...` line Slurm detects, and use that as `content`.

The `partitions` keys supported by the upstream template include
`nodes`, `default`, `hidden`, `state`, `allowgroups`, `allowaccounts`,
`allowqos`, `disablerootjobs`, `maxtime`, `defaulttime`,
`TRESbillingweights` and a free-form `content` string for anything else.

### Controller / accounting node (`agents/hpc-ctl01.example.com.yaml`)

```yaml
classes:
  - role::computing::slurm

role::computing::slurm::slurmctld: true
role::computing::slurm::slurmdbd: true
role::computing::slurm::slurmd: false     # don't run jobs on the controller

# Controller settings
role::computing::slurm::slurmctld::port: 6817
role::computing::slurm::slurmctld::metrics:   # only used for Slurm >= 25.11.1
  - jobs
  - nodes
  - scheduler

# Accounting DB tuning
role::computing::slurm::slurmdbd::buffer_pool_size: '2G'
role::computing::slurm::slurmdbd::log_file_size: '256M'

# Accounting DB password (see note below) - encrypt with eyaml
slurm::slurmdbd::storagepass: >
  ENC[PKCS7,...]
```

> **Set `slurm::slurmdbd::storagepass`.** The upstream module ships a
> hard-coded default password for the `slurm` MySQL user. LinuxAid does
> not override it, so always set your own via Hiera on the `slurmdbd`
> node.

### Compute nodes (`agents/hpc-node01.example.com.yaml`, ...)

```yaml
classes:
  - role::computing::slurm
```

`slurmd` defaults to `true`, so compute nodes need nothing beyond the
shared settings.

### Bringing the cluster up

1. Apply on the controller first (noop, then for real), then on the
   compute nodes.
2. On the controller, register the cluster in accounting if it's not
   already there:
   ```bash
   sacctmgr -i add cluster <ClusterName>
   ```
3. Check the cluster:
   ```bash
   sinfo
   scontrol show nodes
   srun -N1 hostname
   ```

## Munge key

The `munge_key` parameter accepts either:

- **A string** (recommended): the key content, stored with eyaml. It is
  passed through `node_encrypt` so it never appears in clear text in the
  catalog. Generate a key, for example, with:
  ```bash
  dd if=/dev/urandom bs=1 count=1024 2>/dev/null | base64 -w0
  ```
  then encrypt the output with eyaml (see the [Eyaml Guide](../guides/eyaml.md)).
- **An Obmondo file source** (`obmondo:///<path>`): a file shipped from
  the customer's files repository. This is not encrypted by the role.

The same key must be used on every node in the cluster.

## JWT authentication

To enable `auth/jwt` (required for `slurmrestd` and Slurm Web), provide
an HS256 key as an Obmondo file source:

```yaml
role::computing::slurm::jwt_key: 'obmondo:///slurm/jwt_hs256.key'
```

The key is deployed to `/var/spool/slurm/jwt_hs256.key` and
`AuthAltTypes=auth/jwt` is added to `slurm.conf`.

## Slurm Web (optional)

Enable the Rackslab Slurm Web UI on the controller. This also pulls in
`role::web::haproxy`, and requires `jwt_key`, `slurm_agent`,
`slurm_gateway` and `slurm_policy` to be set:

```yaml
role::computing::slurm::slurm_web: true
role::computing::slurm::noop_value: false   # applies to the Slurm Web resources
role::computing::slurm::jwt_key: 'obmondo:///slurm/jwt_hs256.key'

role::computing::slurm::slurm_agent:
  service:
    cluster: 'hpc'
  slurmrestd:
    jwt_mode: 'static'
    jwt_token: 'ENC[PKCS7,...]'

role::computing::slurm::slurm_gateway:
  service:
    interface: 'hpc-ctl01'
    port: 5011
  ui:
    host: 'https://slurm.example.com'
  authentication:
    enabled: true
  ldap:
    uri: 'ldaps://ldap.example.com:636'
    user_base: 'ou=people,dc=example,dc=com'
    group_base: 'ou=groups,dc=example,dc=com'
    bind_dn: 'cn=slurm-web,ou=services,dc=example,dc=com'
    bind_password: 'ENC[PKCS7,...]'
  agents:
    url: 'http://localhost:5012'

role::computing::slurm::slurm_policy:
  roles:
    user: 'ALL'
    admin: 'hpc-admins'
  user:
    actions: 'view-stats,view-jobs,view-nodes'
  admin:
    actions: 'view-partitions,view-qos,view-accounts,view-reservations'
```

The Slurm Web packages come from the Rackslab repository, which the role
adds automatically.

## Upgrading Slurm

1. Make the new packages available in your repository.
2. Bump `role::computing::slurm::slurm_version` in the shared Hiera
   level. The version pin/lock is updated on every node.
3. Follow Slurm's upgrade order: `slurmdbd` first, then `slurmctld`,
   then the compute nodes. Apply Puppet in the same order.
4. Watch the `slurm_node_version_info` metric to confirm every node
   reports the new version.

Crossing 25.11.1 switches monitoring from the exporter sidecar to the
native `/metrics` endpoints automatically.

## Parameter Reference

See the generated [role REFERENCE](../../modules/enableit/role/REFERENCE.md)
(`role::computing::slurm`, `role::computing::slurm::slurmctld`,
`role::computing::slurm::slurmdbd`) for the full list of parameters.

## Related Documentation

- [Roles Reference](./README.md)
- [Eyaml Guide](../guides/eyaml.md)
- [Slurm documentation](https://slurm.schedmd.com/documentation.html)
- [ULHPC puppet-slurm](https://github.com/ULHPC/puppet-slurm)
