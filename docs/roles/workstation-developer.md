# Developer Workstation Role (`role::workstation::developer`)

## Overview

The `role::workstation::developer` class manages a developer's laptop or
desktop: it enforces endpoint security settings and installs development tools,
without the parts of LinuxAid that only fit a server.

It supports Ubuntu, Debian and the RedHat family. The screen lock is for GNOME.

## What It Does

- **Screen lock**: locks after 10 idle minutes. Users can't change or disable it.
  It applies from the next login.
- **Firewall**: blocks incoming connections from Wi-Fi and wired networks, also
  to ports that Docker publishes. Containers, VMs, VPNs and connections on the
  laptop itself still work. Ping and finding printers do too.
- **Updates**: installs updates in the background with `unattended-upgrades`
  (security updates) or `dnf-automatic`. It never reboots.
- **Disk encryption**: reports whether the root disk is encrypted, in the
  `root_encrypted` fact. Encryption can't be turned on later, so
  [install the laptop](../guides/ubuntu-laptop-install.md) with it.
- **Applications and USB devices**: reports which applications are installed and
  which USB devices were plugged in. See [Reports](#reports).
- **Development tools**: VS Code, Google Chrome, `gcc`, `git`, `git-lfs`, `jq`,
  `make` and `unzip`. [Mattermost and NetBird](#mattermost-and-netbird), and
  [the tools for KubeAid, ClusterAid and LinuxAid](#obmondos-tools), can be
  turned on.
- **Blocked websites**: blocks the websites you list in Chrome and Firefox. See
  [Blocking Websites](#blocking-websites).

The agent's scheduled runs only report what they would change. The settings and
tools above are the exception: the role sets `noop: false` on them, so they are
applied in those runs too.

## What It Leaves Alone

Compared to a server, the role does not:

- create the `obmondo-admin` account, or manage `sshd`
- send monitoring data, as a sleeping laptop would raise alerts.
  [Wazuh](#security-monitoring) can be turned on separately.
- run `linuxaid-cli system-update`, which reboots after a kernel update. If the
  machine had another role before, its timer is removed.
- manage DNS, the timezone, or apt pins

## Usage

Assign the role in `agents/<certname>.yaml`:

```yaml
classes:
  - role::workstation::developer
```

To add Docker, put its role second:

```yaml
classes:
  - role::workstation::developer
  - role::virtualization::docker

common::system::user_groups:
  alice:
    - docker
```

Docker is only reported in the scheduled runs. To install it, run this on the
laptop. It applies everything LinuxAid manages there, so read the report first:

```bash
sudo /opt/obmondo/bin/linuxaid-cli run-openvox
sudo /opt/obmondo/bin/linuxaid-cli run-openvox --enforce
```

Members of the `docker` group can become root on the machine.

## Configuration

```yaml
# Lock after 5 minutes instead of 10
role::workstation::developer::lock_after_minutes: 5

# Install more packages, in addition to the ones above
common::system::package::manage:
  shellcheck:
    noop: false

# Don't install VS Code or Google Chrome
common::software::vscode::manage: false
common::software::chrome::manage: false

# Block USB devices
role::workstation::developer::block_usb: true

# Let others on the network reach a web server on this laptop
role::workstation::developer::allow_incoming_ports:
  - 8080
```

### Blocking USB Devices

By default USB devices are only reported. With `block_usb: true`,
[USBGuard](https://usbguard.github.io/) blocks them right away, except:

- keyboards, mice, YubiKeys, headsets, webcams and hubs
- devices that are built into the laptop, such as Bluetooth

So USB sticks and disks, phones, printers and network adapters stop working,
**including the network port of a docking station**. Phones still charge. To
allow a device, add its ID from `lsusb`:

```yaml
role::workstation::developer::allow_usb_devices:
  - 0bda:8153
```

An ID stands for a model, not for one device: allowing a USB stick allows every
stick of that model. To see what was blocked, run this on the laptop:

```bash
sudo usbguard list-devices --blocked
```

It has two limits: somebody with `sudo` on the laptop can get around it, and a
stick that is plugged in while the laptop starts works for a few seconds, until
USBGuard runs.

### Blocking Websites

List the websites by domain. A domain also blocks its subdomains, so
`facebook.com` blocks `www.facebook.com` too:

```yaml
role::workstation::developer::block_websites:
  - facebook.com
  - tiktok.com
```

They are blocked in Google Chrome and Firefox, also in private windows, and
users can't turn this off in the browser. Chrome picks up a changed list by
itself, Firefox when it starts again. Remove the list to unblock them.

For this, LinuxAid manages Firefox's whole policy file,
`/etc/firefox/policies/policies.json`. Other browsers, such as Chromium or one
that a user installs with Flatpak, are not covered. Somebody with `sudo` on the
laptop can get around it.

### Mattermost and NetBird

Turn on the Mattermost desktop app, on Ubuntu and Debian:

```yaml
common::software::mattermost::manage: true
```

Turn on NetBird with your NetBird server and a setup key. Encrypt the key with
hiera-eyaml:

```yaml
common::network::netbird::enable: true
common::network::netbird::server: https://netbird.example.com:443
common::network::netbird::setup_key: ENC[PKCS7,...]
```

The laptop joins NetBird with the setup key, not with the user's login. NetBird
connects through NAT and its relays, so the laptop's firewall needs no open port
for it.

With `auto_updates` on, Chrome and Mattermost get their updates in the
background, like the system updates.

### Obmondo's Tools

Turn on ClusterAid, and the tools to work on KubeAid, ClusterAid and LinuxAid,
on Ubuntu and Debian:

```yaml
role::workstation::developer::obmondo_tools: true
```

| Tool | For | Installed from |
| --- | --- | --- |
| `clusteraid` | ClusterAid | its `.deb` package on GitHub |
| `kubectl`, `helm` | KubeAid | the Kubernetes and Helm repositories |
| `kubeseal` | KubeAid's sealed secrets | its release on GitHub |
| `go` | ClusterAid | go.dev |
| `puppet-lint`, `yamllint`, `bundle` | LinuxAid | Ubuntu or Debian |

While it is off, none of them are installed. Turning it off later leaves them
installed.

With `auto_updates` on, kubectl and helm are kept up to date. kubectl comes from
the repository for Kubernetes 1.35, so it works with clusters on 1.34 to 1.36.
ClusterAid, kubeseal and Go stay at the versions in the role's data,
`modules/enableit/common/data/role/role::workstation::developer.yaml`. To update
one, change its version together with its checksums. Go downloads a newer Go by
itself when a project needs one.

ClusterAid's local clusters run in Docker. To add Docker, see [Usage](#usage).

### Locking a Misplaced Laptop

If a laptop is misplaced, LinuxAid can lock it without deleting any files — a
reversible first step before [clearing it](#clearing-a-lost-laptop). Set
`lock_laptop` to the laptop's own certname:

```yaml
role::workstation::developer::lock_laptop: laptop01.abcde12345
```

On its next agent run, which needs the laptop to be on and online, LinuxAid:

- locks and expires all human user accounts with a home directory in `/home`
  (blocking password, SSH key, and fingerprint logins)
- terminates any active sessions for those users

No files are deleted. To unlock the laptop once it is found, remove
`lock_laptop` and the next agent run restores the accounts to their previous
state.

Any value other than the laptop's own certname does nothing, apart from a
warning in the report.

### Clearing a Lost Laptop

If a laptop is lost or stolen, LinuxAid can delete the users' files on it. Set
`clear_files` to the laptop's own certname:

```yaml
role::workstation::developer::clear_files: laptop01.abcde12345
```

On its next agent run, which needs the laptop to be on and online, LinuxAid:

- logs out the users with a home directory in `/home`
- deletes everything in those home directories, also hidden files such as SSH
  keys, browser profiles and saved logins
- deletes everything in `/root`, `/tmp` and `/var/tmp`
- removes all Docker containers, images and volumes, also running ones

Ubuntu, the installed software and the user accounts stay, so the laptop still
starts and the users can log in to an empty home directory. Files that somebody
saved in other places, such as `/opt` or `/srv`, also stay.

While the setting is there, every agent run deletes the files again. Remove it
before the laptop goes back to its user.

Any value other than the laptop's own certname does nothing, apart from a
warning in the report. This keeps a value that was copied into another laptop's
file from deleting files there.

The [encrypted disk](#what-it-does) still protects a laptop that is off or never
goes online. Also take away the laptop's other access, such as its VPN and the
user's logins.

### Security Monitoring

The Wazuh agent reports known vulnerabilities, changed system files and security
logs to your Wazuh server. It isn't an antivirus scanner. It is off by default;
the [Wazuh guide](../guides/wazuh-agent.md) shows how to turn it on.

## Reports

The agent sends these facts to the Puppet server on every run:

| Fact | Contents |
| --- | --- |
| `applications` | Applications in the application menu, snaps and flatpaks, with their versions. `unpackaged` lists menu entries that no package installed. |
| `usb_devices` | USB devices that are plugged in, or were in the last 7 days, whether they are storage, and whether they were blocked. |
| `root_encrypted` | Whether the root disk is encrypted. Only set on physical machines, and not for a ZFS root. |
| `packages` | Every `deb` or `rpm` package, including command-line tools. |

Query them in PuppetDB:

```bash
# Applications on one laptop
puppet query 'facts[value] { name = "applications" and certname = "laptop01.your-org" }'

# Laptops that have a certain application
puppet query 'fact_contents[certname, value] { path ~> ["applications", ".*", "ngrok"] }'

# USB devices on every laptop
puppet query 'facts[certname, value] { name = "usb_devices" }'

# Laptops that a USB stick or disk was plugged into
puppet query 'fact_contents[certname, path] { path ~> ["usb_devices", ".*", "storage"] and value = true }'

# Laptops without disk encryption
puppet query 'inventory[certname] { facts.root_encrypted = false }'
```

Or on the laptop itself:

```bash
sudo /opt/puppetlabs/bin/puppet facts show applications usb_devices
```

`applications` doesn't include what users install in their own home directory,
such as AppImages, or with `npm` or `pip`.

## Related Documentation

- [Install Ubuntu on a Laptop](../guides/ubuntu-laptop-install.md)
- [Full Host Management](./full_host_management.md)
- [Roles Reference](./README.md)
