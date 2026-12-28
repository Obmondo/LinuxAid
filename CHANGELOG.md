# Changelog

All releases and the changes included in them (pulled from git commits added since last release) will be detailed in this file.

## LinuxAid Release Version v1.8.18

### Features
- a44a1288 feat(monitor): stop monitoring systemd units that match a regex
- 35686f52 feat(monitor): enable disk mount and NFS alert toggles
- 10661fd0 feat(monitor): enrol Wazuh agents into groups
- 4f2ddaa9 feat(monitor): add a class for the Wazuh agent
- 008f1783 feat(monitor): enable osquery by default
- dd7f1543 feat(repository): allow exclude for deb mirrors synced with debmirror
- 3ca65e1b feat(monitor): add obmondo_osquery fact that reports osquery rows

### Bug Fixes
- 9612d268 fix(slurm): default noop_value to undef so services follow the agent
- 41956f80 fix(slurm): apply role noop_value to the slurm daemon services
- 58874e5b fix(logrotate): add noop_value so noop nodes drop duplicate syslog rule
- 426f8575 fix(nivisa): override NI dkms BUILD_DEPENDS so modules build on new kernels
- 7d51d3cb fix(monitor): warn about regex entries in the service down blacklist
- 3dee51af fix(eit_haproxy): stop installing haproxyctl
- 6ecb9d59 fix(monitor): don't count the sshd privsep user in ssh_sessions
- 67829c44 fix(monitor): skip dellhw exporter on Ubuntu 24.04 and 26.04
- bf9f1d15 fix(el9): use system nobody for nfs and order mail resources after postfix

### Configuration Changes
- 12243ec1 chore: updated puppet-sanoid module v0.1.0 -> v1.0.2
- 097a44db chore(monitor): remove the process exporter

### Other Changes
- 9d02c55e repository: stop reposyncing focal for Docker and Microsoft apt
- ad3122dd Bump linuxaid-cli to 1.13.0
- 7f21fd6e refactor(monitor): manage the Wazuh agent's config with a template
- c2c736e2 refactor(monitor): empty the Wazuh token file once the agent is enrolled
- ad07f4b2 refactor(monitor): enrol the Wazuh agent from its systemd service
- 02b3dfaf rustdesk: use t64 package names for client deps on Ubuntu 26.04

## LinuxAid Release Version v1.8.17

### Features
- 4daf29a3 feat(monitor): alert when an offsite backup stops succeeding
- 9919c58a feat(rustfs): optional Keycloak/OIDC console SSO via role::storage::rustfs::oidc
- 6750cb19 feat(backup): share one offsite upload helper between gitea and mailcow
- 5758aaf0 feat(mailcow): copy the backup offsite with restic
- f5ef2652 feat(mailcow): verify the nightly backup and copy it offsite
- 934af8a0 feat(rustfs): set the image version from role::storage::rustfs
- 047f1284 feat(sudo): let sudoers rules apply in noop via noop_value
- e35088fd feat(mailcow): manage the rspamd IP whitelist
- b20e14af feat(mailcow): manage SOGO_URL_ENCRYPTION_KEY
- cea854ec feat(mailcow): run upstream compose from the checked out tag

### Bug Fixes
- 14c4898f fix(updates): purge unattended-upgrades only on Debian
- 24234690 fix(haproxy): keep basic_config valid on HAProxy 1.8
- c60152ec fix: allow turrisos with netbird installation with required configurations
- 291ea21a fix: resolve OpenSSL 3.2+ certificate validity error on Ubuntu 26.04
- 5b393fe9 fix(docker): optionally prune anonymous volumes in the nightly docker prune
- 1b6356b8 fix(mailcow): log each backup message once under systemd
- 56a5f1bb fix(mailcow): keep tar's file list out of the journal
- fb02a6e6 fix(gitea backup): enforce the backup timer in noop runs too
- 2a0fe4ba fix(gitea backup): keep the timer across reboots without a boot-time backup
- 6f358486 fix(mailcow): stop the backup from starting at boot and hanging
- 774e7ea3 fix(mailcow): show the deployed version in the UI
- 70115ac9 fix(mailcow): stop puppet from changing a healthy mailcow on every run
- 315ba3d6 fix(repository): allow CRB in yum mirror sections

### Configuration Changes
- 11cbd167 chore: updated puppet-rustdesk module v1.1.6 -> v1.2.0
- fc026e1e chore: updated puppet-rustfs module v1.1.3 -> v1.2.0
- e264f886 chore: updated puppet-rustfs module v1.1.2 -> v1.1.3
- 3c758c45 chore: updated puppet-rustdesk module v1.1.5 -> v1.1.6

### Other Changes
- 85051fb7 docs(role): add Slurm HPC cluster role guide
- 82ac1c0d repository: stop reposyncing Ubuntu focal dists
- b9d5a86b refactor(mailcow): shorten the backup script
- d058e838 revert: keep the plain aws-cli offsite copy instead of restic
- 9de3f97a doc: fix outdated text and links in the README and eyaml guide
- 7680632b doc: add a Quick Start and a Getting Started guide

## LinuxAid Release Version v1.8.16

### Bug Fixes
- 37eadb63 fix(hiera): expand tags with mapped_paths, not obmondo_tag_0..9
- a1b5bc36 fix(role): drop the stale pluginsync fact cache on KubeAid nodes
- f406541b fix(system): don't write the obmondo_system facts on KubeAid nodes

### Other Changes
- d4ad0ec5 Bump linuxaid-cli to 1.12.0

## LinuxAid Release Version v1.8.15

### Features
- 1648bc42 feat(updates): set up the timer only with enable, drop snapshot
- cb218bc0 feat(repo): pin Ubuntu to the snapshot date through snapshot.ubuntu.com
- 297bb408 feat(functions): let ensure_dir map 'present' to 'directory'
- c300f9ff feat(haproxy): let a domain require a bearer token

### Bug Fixes
- f5a2707a fix(updates): purge unattended-upgrades instead of writing 20auto-upgrades
- 2258d9cf fix(nvidia): list each OS's kernel headers package instead of deriving it
- a512eaa2 fix(nvidia): install kernel headers so DKMS builds the driver for each kernel
- 7bad3b1d fix(eit_users): delete a departed user's home so its SSH keys go too
- c0e0eead fix(eit_users): leave an absent user's home and keys alone
- 4afae9a1 fix(nvidia): name the armored CUDA apt key cuda.asc so apt can read it
- 3879f8ae fix(dns): apply noop_value to systemd-resolved nameservers

### Other Changes
- 51bac347 refactor(repo): drop the manage_auth_conf switch
- f0693fd4 refactor(eit_users): manage the home with one resource via ensure_dir

## LinuxAid Release Version v1.8.14

### Features
- c7ec1647 feat(repo): mirror and configure Rocky CRB repo
- c627d439 feat(perforce): support the p4-* packages used from 2025.1
- 81a1c8a3 feat(role): load common::system::updates for role::kubeaid

### Bug Fixes
- 1f9cba72 fix(perforce): refresh the Perforce package signing key
- 9328f5d8 fix(perforce): stop p4dctl.service from starting p4d at boot
- 20e466d2 fix(perforce): keep a hand-installed license when no content is set
- 91db2246 fix(certs): include the CA chain in the combined manual cert file
- ce685c44 fix: force the sort commands to use the C locale
- c474570d fix: add lc all to comm command in haproxy-dump-certs.sh
- 112036c2 fix: update openvox-agent version to 8.32.0
- 106a2417 fix: trigger certificate update upon san mismatch
- 57ab289e fix(jenkins): compile, install, start and secure current Jenkins LTS
- 62f3c31a fix(perforce): install the Git Connector package
- c86c35a0 fix(perforce): remove the trailing glob from the versionlock release
- f145fa86 fix(perforce): apply access_mysql_from to the ICManage database
- 6ceec6b2 fix(mysql): use profile::db::mysql in icmanage and the mysql exporter
- acc51877 fix(perforce): replace the legacy hostname fact

### Configuration Changes
- 2761232f chore: updated puppet-docker module v10.3.0 -> v10.5.0
- 212d66f2 chore: updated puppet-jenkins module v6.1.0 -> v7.0.0

### Other Changes
- e6a013fe refactor(eit_haproxy): tidy haproxy-acme-renew.sh for readability
- 219d275b gitlab_ci_runner: support multiple shell runners for the gitlab-runner user
- 0786df2e Bump linuxaid-cli to 1.11.6
- 5a655dfd Disable APT unattended upgrades and manage system updates on kubeaid

## LinuxAid Release Version v1.8.13

### Features
- 9cb09939 feat: add request for masquerading and forwarding for non turris

### Bug Fixes
- a313bed2 fix: add the inbound masquerade rule for turris router peers
- 12506177 fix(gitlab): remove gitlab-puma-bug service and timer

### Configuration Changes
- e0762184 chore: updated puppet-rustfs module v1.1.1 -> v1.1.2

### Other Changes
- ae0453d2 Fix PyCharm download URL and RHEL netcat package name
- ef45a93c gitea backup: don't enable the timer into timers.target
- 57786d64 gitea backup: skip the bleve index in the dump

## LinuxAid Release Version v1.8.12

### Bug Fixes
- b36a3db4 fix: restart docker compose services upon system restart
- 544393ff fix(eit_repos): keep 2 kernels when /boot is under 1G

### Configuration Changes
- 18df863d chore: updated puppet-rustfs module v1.1.0 -> v1.1.1

### Other Changes
- 67f890bd Revert "profile::system::sudoers::conf: drop rules sudo-rs can't parse" (#172)
- f8c4d935 common::monitor::scom: remove SCOM rules when enable is false
- b25fc0ef common::monitor: fix SCOM class name in include
- 3d95779c profile::system::sudoers::conf: match sudo-rs wildcard rules exactly
- 1b222a06 role::package_management::repo: bump repository-snapshot image to v3.1.7 (snapshot at 10:00 UTC Sunday)
- 04223b66 profile::system::sudoers::conf: drop rules sudo-rs can't parse
- f45f5520 Bump linuxaid-cli to 1.11.5

## LinuxAid Release Version v1.8.11

### Bug Fixes
- 2dbe6a73 fix(pam): use pam_pwquality instead of pam_cracklib on RedHat 9
- cf67fef1 fix(sssd): use root:sssd 0640 for sssd.conf on Ubuntu 26.04

### Other Changes
- ba0b07be ldap.conf: drop sasl_secprops maxssf=0

## LinuxAid Release Version v1.8.10

### Features
- 85b4f2eb feat: add turris service window support
- fd4a8eb2 feat(netbird): masquerade the LAN into the mesh on TurrisOS

### Bug Fixes
- 6a164bee fix(dns): ship both root trust anchors to systemd-resolved before 258
- 5bcc7b64 fix: wrap yum-system-upgrade.service resource in RedHat os_family condition
- 6852b965 fix: Ubuntu 26.04 support for pam and sshd
- 7bce6f28 fix(firewall): read allow_k8s from its own parameter, not allow_docker
- cb045450 fix(firewall): ignore Cilium chains instead of Calico in the purge lists
- c431d90f fix: remove redundant requires param from haproxy dump certs timer
- daa9d358 fix: rectify missing install section wanted by for haproxy dump certs timer

### Configuration Changes
- 71971fa6 chore: update the netbird setup for turris docs with traffic forwarding

### Other Changes
- 31f73d37 Bump linuxaid-cli to 1.11.4
- cd30ee19 refactor(dns): write the root trust anchors as a heredoc
- 186be0cf refactor(role): remove the retired Kubernetes roles and vendored module
- d1d2ab23 gitea backup: type the eyaml secret as a plain String
- 641d3c5c gitea backup: close two gaps the 7 October loss exposed
- d83aa82f gitea backup: correct the cause of the upload stalls
- e1e38749 gitea backup: use the upload settings that actually measured best
- a3826b80 gitea backup: verify the upload landed, stop trusting exit status

## LinuxAid Release Version v1.8.9

### Features
- c188a0e2 feat(turrisos): run prometheus and node exporter under procd
- c98bc313 feat(prometheus): move the prometheus agent to 3.15.0
- b175612c feat(haproxy): make the ACME renewal threshold configurable
- 787702dd feat(systemd): manage the systemd-networkd service on Ubuntu 26.04
- f7d8d878 feat(haproxy): renew native ACME certificates one at a time
- f4dc5f0c feat(zfs): allow sanoid snapshots without a replication
- abfa7526 feat(zfs): allowing to set attributes (like acltype: posix) for ZFS datasets
- db7f6241 feat(smtprelay): optional submission on port 587
- 8129ab0b feat(role): load authentication for role::kubeaid
- 9e8f7f2b feat(role): load common for role::kubeaid with subsystems off by default

### Bug Fixes
- 27c57260 fix: prevent re-download linuxaid-cli if current exists and is latest
- 1a75e516 fix: install sudo package required for obmondo-admin user creation
- 61b7818f fix: enable obmondo_admin users login for turris routers
- 0542f026 fix: add wireguard port firewall using nftables
- 93bc7d8a fix: remove firewall configs for netbird client which was meant for netbird server
- f4d1b098 fix: replace hocon_setting with tojson
- 9143e489 fix: add lscpu as default_packages for turris routers
- c7ea6d6a fix(openvox): raise the default agent version to 8.28.1
- 66d5e320 fix(common): always create the obmondo group and directories
- d191910d fix(openvox): pin a version that exists for Ubuntu 26.04
- 2eef4293 fix(common): disable the dns and mtail exporters on Ubuntu 26.04
- 094e27af fix(repository): allow resolute in mirror types
- 085418ac fix(zfs): shifting from Puppetlabs to OpenVox maintained ZFS core module
- 30c103c0 fix(haproxy): speed up catalog compile on large haproxy nodes
- 0eb5ac32 fix(wireguard-exporter): Added a bin_name field to match constructed service file ExecStart field to correct binary name
- 7bb695f4 fix: remove version handling for rustdesk client and server
- 66a91bc5 fix: remove version handling for rustfs
- 51dba52e fix(splunk): stop forwarder app config drifting on long-lived hosts
- e39f4f35 fix(common): declare sudoers.d in common::system when sudo is managed
- 675bc646 fix(manifests): move defaults.pp into site.pp
- 6090cddb fix(role): switch off role::kubeaid's default classes one by one

### Configuration Changes
- 96090f3f chore: added puppet-sudo module @feat/add-openwrt-support
- d859c36f chore: added puppet-nftables module v7.5.0
- bc7b3c39 chore: updated puppet-firewall module v8.2.0 -> v8.6.0
- 897cd2ea chore: updated puppet-simplib module @fix/tmp_mounts-nil-mountpoints
- ac64f480 chore: update module versioning script to prevent sed from crashing when a branch contains /
- 4e8c755b chore: add os hiera for ubuntu raccoon
- 50e73e8d chore: update turris setup doc with dns configs
- c438b6ec chore: updated puppet-rustdesk module v1.1.4 -> v1.1.5
- ff882f06 chore: updated puppet-rustfs module v1.0.0 -> v1.1.0
- 64712331 chore: updated puppet-sudo module v9.0.2 -> v10.0.0
- 8f2c8eb1 chore: added puppet-puppetlabs-zfs_core module v2.0.1
- fa9c1c47 chore: mask cusomer id in the turrisos setup doc
- bb479563 chore: updated puppet-rustdesk module v1.1.3 -> v1.1.4
- 776de823 chore: updated puppet-rustdesk module v1.1.2 -> v1.1.3
- a4212944 chore: updated puppet-rustdesk module v1.1.1 -> v1.1.2
- 20e7140f chore: updated puppet-rustdesk module v1.1.0 -> v1.1.1
- 5f6963da chore: updated puppet-rustdesk module v1.0.3 -> v1.1.0
- 4d183d56 chore: update linuxaid installation for turrisos docs
- a9efc743 chore: update rustfs container image to stable version 1.0.0
- 6562c857 chore: updated puppet-rustfs module v0.1.2 -> v1.0.0

### Other Changes
- 6dbb4561 rustfs: let the role pin the publish address
- 4a359414 eit_repos: serve Dell GPG keys from module files
- af57ea84 docs: add SECURITY.md
- e0074e67 Revert "Revert "feat: add the fail2ban""
- 9c967064 Add optional myorigin support to common::system::mail and role::mail::smtprelay

## LinuxAid Release Version v1.8.8

### Features
- 33407c39 feat(apache): support optional ssl_ca on vhosts
- 9a6ea4a5 feat: add fail2ban support for LinuxAid
- 65f5a010 feat(thinlinc): accept a list of vsmserver admin emails
- 927cba3d feat(thinlinc): add Web Access parameters from ThinLinc 4.20 and 4.21
- 914d0e41 feat(rustdesk): add support for HAProxy domain expose and documentation

### Bug Fixes
- aeeea5ca fix: force Exec noop=>false in common::system::certs so cert trust updates actually run
- 8ec7c880 fix: report the real error when roles cannot be mixed
- a2576e99 fix: point fail2ban Puppetfile pin at voxpupuli, not dhoppe
- 073bf905 fix(thinlinc): retire the xinit.log session log copying
- d33b775e fix(thinlinc): keep the web services off the agents
- 567107ca fix(thinlinc): start the ThinLinc services at boot
- cc295ee9 fix(thinlinc): purge licenses that are no longer in the source directory
- fb09f0df fix(thinlinc): keep session log rotation working on ThinLinc 4.21
- 809c814a fix: install latest haproxy for both manual and basic config approaches
- ea6e4b56 fix: ensure haproxy 3.x correctly maps to the latest version
- 676cc33a fix: update haproxy dump certs script to analyze unused domain expiry threshold prom files
- 6d852754 fix: update haproxy dump certs script to reduce noise
- d2cabfce fix: ensure prometheus scrape jobs are filtered and collected based on certname
- 28c3daee fix: pin haproxy version to 3.2 as default while adding support for other lts releases and handle version bugs
- d0e27cf2 fix: remove expose param for rustdesk since it's expected to setup it alongside haproxy role
- 23e8dcf0 fix: define role haproxy default confuigure value in role rustfs values
- 061b1ac2 fix: move haproxy default values to role heira file and call profile directly via contain in role
- 4c66263f fix: remove apt class declaration to fix eit_repos and eit_haproxy ordering issues
- 73414cb5 fix: wrap apt class to prevent duplicate declaration error
- 28af9964 fix: allow apt to be safely referenced without duplicate declaration errors
- c4057544 fix: set default values for manual_config and configure haproxy params
- bd88a08f fix: set haproxy 3.2.0 default and remove domains dependency from rustdesk and rustfs

### Configuration Changes
- ff44a16d chore(thinlinc): drop the license statistics cron
- 768a6c38 chore: update rustfs container image version to 1.0.0-rc.5
- 0d9f0c75 chore: update the release script with proper config and access validation

### Other Changes
- d6a0aab6 Bump linuxaid-cli to 1.11.3
- 5c1a4e3b Revert "feat: add the fail2ban"
- 3800113a common::backup::gitea: make backup_dir/source_dir hiera-configurable
- 85074de5 test(thinlinc): assert the service units are enableable
- 1778e450 test(thinlinc): cover the new Web Access parameters

## LinuxAid Release Version v1.8.7

### Bug Fixes
- 7b4485c1 fix: update the update_puppetfile script to differentiate refs based on tag, branch, and commit SHA + update rustfs module to v0.1.2
- fd97b877 fix(apache): default vhost port so vhosts bind an address

### Configuration Changes
- c5b7e4e7 chore: update linuxaid-cli to v1.11.0 with checksums
- 6e955c4f chore(default-repos): added cloudflared repository configuration in repo mirror defaults

### Other Changes
- 8f66f8ee eit_repos::yum::centos_base: use vault archive for CentOS < 8
- 56b7ddbd Revert hiera.yaml datadir test hack back to %{hiera_datapath}
- 214cb9f9 Hardcode hiera datadir to abbnoa6nlk/splunk_forwarder_10_2_2 for testing
- 386fbe5c Fix constant leak, unmanaged cache path, return_type violation, and write race
- 9ae73a0b Add automated Splunk forwarder version updates

## LinuxAid Release Version v1.8.6

### Features
- 50b13494 feat: add rustfs role and profile with haproxy integration

### Bug Fixes
- 695b6426 fix: bypass legacy letsencrypt facts in sort_domains_on_tld for native acme
- bc656487 fix: move haproxy configs from rustfs profile to role
- a8fb43e9 fix: add hiera data for rustfs
- d4871318 fix: remove unnecessary configs ingestion and restrict role values
- 1b9cd620 fix(repository/microsoft): add new Microsoft signing key for resolute (26.04) mirror
- fad39b85 fix: update the puppet file script to handle commit hash and branch
- b3f40b33 fix: use absolute raw urls for the readme hero logo so the docs site finds it

### Configuration Changes
- 4bbb3885 chore: add doc to generate haproxy cert manually
- b576209e chore: update rustfs container image version to 1.0.0-rc.3
- d4f827aa chore: updated puppet-rustfs module @v0.1.1
- e2656482 chore: updated puppet-rustfs module @v0.1.0
- 42a47a92 chore: pin puppet-rustfs module @feat/add-puppet-rustfs-module

### Other Changes
- 64f53d3f Make role::mail::smtprelay inherit ::role::mail
- 9b3a0703 Fixed the rendering issue
- 7698c2bd Updated the config changes based on the new gitlab version configuration
- 1b65db48 Expose nvidia_driver packages via common::software and vendor the CUDA apt key
- 10f8f0af initial description of WHY

## LinuxAid Release Version v1.8.5

### Bug Fixes
- 431ce38a fix(gitea-backup): set S3 multipart chunk size to 64MB
- 5705c297 fix: correct the teleport manage data key to the real enable param
- 8e8b277c fix: correct the authentication purge_user data key to the real purge_users param
- 9eb9c021 fix: move the slurm metrics role default onto slurmctld, where the param actually lives
- 63592d94 fix: point the db backup env files at common::backup::conf_dir instead of the nonexistent __conf_dir
- f2a064dd fix: always contain the opensearch ssl gate class, not only under dashboard
- 2d6cc6c7 fix: restore mod_php as the piwik php engine

### Configuration Changes
- 9fe76224 chore: bump linuxaid-cli to 1.10.0

### Other Changes
- f8c6d463 refactor: drop the readerless common::backup lvm param
- 6de1de6c refactor: drop the common::monitor::postfix enable_stats key; the class is gone
- ce5d9f05 refactor: drop the dead enable_multipath key; manage_multipath already defaults to false
- ebddc594 refactor: drop the dead common::system::grub manage key; the class only takes parameters
- 6c4d61fc refactor: drop five dead common/data keys whose class or param no longer exists
- 328fcc9a refactor: drop the role::virtualization::docker __blendable key; the class has no such param
- 9e2fb4a8 refactor: drop five dead role::db::elasticsearch data keys whose params no longer exist
- 9d2ee6b8 refactor: drop dead per-OS role::web::haproxy data keys superseded by eit_haproxy's own
- 8357380c refactor: drop the always-on install_default_packages param and its data key
- 56ea7a3f refactor: drop the never-set common::system::utility::atop install param and its data key
- 3119cf8b refactor: drop the unrendered mysql snapshot backup template and its six sole-reader params
- b54dbba6 refactor: drop 18 never-set common::system::mail params and inline their values
- 136f635b refactor: drop 20 default-pinned common::system::mail pass-throughs from role::mail::postfix
- 1d168386 refactor: drop four never-set rsyslog log toggles and inline their values
- 1f6085fb refactor: drop three never-set common::logging::logrotate params and inline their values
- 01f3f2c2 refactor: drop three never-set common::storage::zfs params and inline their values
- 84c107db refactor: drop the unread enable param from common::storage::quota
- 48a6f949 refactor: drop the unread unmount_snapshots param from common::storage::nfs
- 3943aed4 refactor: drop the unread hosts param from common::network::vrrp
- 44b9c226 refactor: inline the three never-set tcpshaker tuning params and drop their data keys
- 3f9d4261 refactor: drop the unread netbird install_method param and its data key
- 861bf649 refactor: drop six never-set common::network::firewall params and inline their values
- 3008b3cb refactor: drop the never-set common::network purge and restart_on_change params
- 0f733f67 refactor: drop 5 never-configured common::backup::db::mysql params and read them from common::backup::db
- b7f35b64 refactor: drop 6 never-configured common::backup::db::mysql::xtrabackup params and read them from common::backup::db
- bb4b3afb refactor: drop 6 never-configured common::backup::db::mysql::mysqlbackup params and read them from common::backup::db
- fdf4113f refactor: drop 6 never-configured common::backup::db::mysql::mysqldump params and read them from common::backup::db
- 5bbde197 refactor: drop 8 never-configured common::backup::gitea params and inline their values
- d26f8096 refactor: drop 10 never-configured common::backup::cassandra params and inline their values
- 2d84e29e refactor: drop 4 never-configured common::backup::borg params and inline their values
- 38da7942 refactor: drop 7 never-configured common::backup params and inline their values
- 341f2c23 refactor: drop 11 never-set sshd params and inline their values in the profile
- 6ef9782b refactor: drop the never-set auditd root_audit_level param and inline its value
- fd3311f1 refactor: drop the motd diplay_system_stats param, it was never set and never read
- 999db703 refactor: drop the never-set sudo ssh_agent_auth param and inline its value
- d2949434 refactor: drop three never-set sssd params and read manage_sssd directly
- e6034c83 refactor: drop three never-set pam params and inline their values in the profile
- 277f93e4 refactor: drop the never-set kerberos manage param and read the parent manage_sssd toggle directly
- 6ea248ff refactor: drop the never-set authentication allow_managed_users param and its unused profile mirror
- 098adc40 refactor: drop the four never-set common::user_management subsystem toggles
- f7af4e96 refactor: drop the always-on autoupgrade param from common::software::openvmtools
- a56628eb refactor: drop the always-on enable param from common::software::ansoftrsmservice
- 46754dba refactor: drop the never-set tmux manage and noop_value params
- 4ebe030b refactor: drop the never-set bash manage and noop_value params
- e7014678 refactor: drop five updates params that no longer reach the update mechanism
- 9b3df2fc refactor: drop the never-set package required_packages param
- 90c885f5 refactor: drop the never-set openvox manage, server_port, config_file and run_agent_as_noop params
- 8ede8bdf refactor: drop the never-set mail relay_domains param
- 4c84e4f3 refactor: drop all eight unconfigured nscd params and inline their values
- af3609ab refactor: drop the never-set limits purge param and its module data key
- 661020dd refactor: drop the never-set dns fallback_nameservers and allow_external params
- a27484df refactor: drop the inert letsencrypt renew, warning, critical and http_01_port params
- b6665a1d refactor: drop the never-set remove_fstrim_cron param from common::system
- ba1ef90a refactor: drop the dead common::monitor manage param
- ff659801 refactor: drop the never-set splunk forwarder forwarder_output param
- e608c6c0 refactor: drop never-set scom_masters, install_sudo_rules and scom_user from the scom class
- 00432faf refactor: minimize prometheus server params from 6 to 2 and drop their ops data keys
- 3fc3a7b0 refactor: inline the ops-only prometheus bin_dir and usershell paths
- 9a50fb07 refactor: drop the never-set exporter config_dir param
- 886ae695 refactor: drop never-set zfs exporter listen_address and exclude params
- f3037968 refactor: drop never-set wireguard exporter enable and listen_address params
- 2fe5838b refactor: drop the dead tcpshaker exporter enable param and never-set listen_port and host
- 434d597c refactor: drop never-set systemd exporter enable and listen_address params
- 72d52ed0 refactor: drop never-set slurm exporter enable and listen_address params
- 06928bc6 refactor: drop never-set security exporter host and config_file params
- ec38d9ba refactor: drop the always-on process exporter enable param and its never-set listen_address
- 8e75ea1c refactor: drop the never-set ntp exporter enable, listen_address and telemetry_path params
- dcefede9 refactor: minimize node exporter params from 36 to 5 and drop the dead collector data keys
- 9d3a338f refactor: drop the dead mysql exporter mysql_port and mysql_monitor_hostname params and inline listen_port
- 6238ec93 refactor: drop never-set mtail exporter listen_address and progs params
- 38a6211b refactor: drop the never-set iptables exporter listen_address param
- 2b507bd0 refactor: inline the never-set haproxy exporter listen_port and host params
- b38aefc9 refactor: drop the dead gitlab_runner exporter enable and host params and inline its listen address
- da5f328f refactor: drop never-set filestat exporter config_file and listen_address params
- 86b1ae24 refactor: drop the never-set elasticsearch exporter listen_address param
- 5c779ee6 refactor: drop never-set dns exporter listen_address and interval_seconds params
- facbe4ce refactor: drop the never-set dellhw exporter listen_address param
- 288a481c refactor: inline the never-set cadvisor exporter host param
- 742be540 refactor: inline the never-set blackbox exporter config_file path
- c7f7f22f refactor: restore mongodb create_admin and ssl as nested gate classes
- 0259fc30 refactor: minimize role::projectmanagement::readthedocs parameters
- d0799ba0 refactor: drop the unconfigured nas role params
- 6f2d456f refactor: inline the single-value web ruby variant param and contain passenger
- f461eab8 refactor: drop the never-set exports param from the storage nfs role
- dec13859 refactor: drop unconfigured foswiki manage_haproxy param and always manage haproxy
- 3a75906f refactor: drop both redis role params, neither was ever configured
- 294ac5d0 refactor: drop the always-on enable_python param from the mod_wsgi role
- acbac49d refactor: drop the always-on enable_python param from the uwsgi role
- f7603589 refactor: inline the single-valued http_server param in the mod_perl role
- df2814f6 refactor: inline the single-valued http_server param in the fastcgi role
- 2dc9316b refactor: inline the single-valued http_server param in the cgi role
- 0ef74faa refactor: drop three never-set reverse_cache role params and inline their values
- 621f7beb refactor: drop both unconfigured wildfly role params
- a55993e5 refactor: drop the unconfigured tomcat http_server param
- 308a361a refactor: drop 3 unconfigured java role params and collapse the variant case
- 3c018629 refactor: drop never-set role::ntpd params and inline their values
- cacaac39 refactor: minimize role::appeng::node parameters
- 3cdd7b5e refactor: drop 5 unconfigured piwik params and declare phpfpm and mysql directly
- 2965117d refactor: drop five never-set easyredmine params and inline their values
- fcaf8103 refactor: drop 2 unconfigured passenger role params, inline their values
- 20611cba refactor: drop 4 unconfigured rubyonrails params and inline their values
- a3b40025 refactor: drop the dead reverse_cache param and inline memcached and password
- 886637d8 refactor: drop 6 unconfigured razor role params and inline their values
- 2e6f01e7 refactor: drop three never-set role::appeng::mod_php params, values kept body-local
- 5b7d46ec refactor: minimize role::webframeworks::wordpress parameters
- 367a96d8 refactor: drop all 10 nginx role params, none was ever configured
- 101ca6c5 refactor: drop all 13 rsyslog role params, none was ever configured
- 79212216 refactor: nest the opensearch ssl pem under its toggle and drop 9 unconfigured params
- b5649ac9 refactor: minimize role::util::kubernetes params from 23 to 6
- 09b8d456 refactor: drop all 19 murmur params, none was ever configured
- 186dafe2 refactor: drop 26 unconfigured postfix params and the dead role data keys
- 64fc48f3 refactor: nest beegfs daemon params under their toggles and drop two dead ports
- fe1eba07 refactor: drop all 35 mongodb params, none was ever configured
- cc6af5f7 refactor: mark gitlab ci runner registration_token as an encrypted password
- b8609b68 refactor: drop lamp php param, its contain was never enabled
- 86fd56aa refactor: drop the never-set web php variant param and let piwik declare its own
- 78ef9e5b refactor: drop the unconfigured s3 manage param
- ae113210 refactor: drop the unconfigured journal_remote output param and inline its path
- afae4c50 refactor: nest loadbalancer_ip under the ha toggle and drop the unset enable param
- 2c498cef refactor: drop 3 unconfigured lxd params and inline their values in the profile
- 62022bbc refactor: drop three unconfigured smtprelay params and inline the listen interfaces
- 047793c9 refactor: drop three unconfigured cassandra params
- 4c68d1ad refactor: drop 7 unconfigured perforce git connector params
- 30016ceb refactor: drop all 8 subversion params, none was ever configured
- b1cd7ed4 refactor: minimize role::projectmanagement::perforce params and fix inert child gates
- 44c83b4f refactor: nest icmanage db params under manage_db and drop 5 unconfigured params
- 57d6afa5 refactor: nest recovery and replication params under their mode and drop allow_remote_hosts
- 272f99bd refactor: nest control-plane params under role::controller
- 9e577525 refactor: nest slurmctld and slurmdbd params under their toggles
- 6dce61c1 refactor: nest ssl cert and key under the ssl toggle
- 457b2686 refactor: nest binlog params under their toggle and fix the profile class reference
- 84008277 refactor: nest kibana params under their toggle and drop two dead params
- 769a04bd refactor: nest backup, registry, mattermost, pages and prometheus params under their toggles
- b6bad3e1 refactor: drop unused apache manage_haproxy param
- 91bb0e5e refactor: drop 6 unconfigured mailcow params and nest acme_contact under letsencrypt
- fce5938e refactor: drop all 35 openvas params, none was ever configured
- ac49ea53 refactor: nest ssl, packagesign and snapshot params under their toggles
- def480ff refactor: drop 5 unconfigured haproxy params and the dead global_hsts key
- 766fddb0 refactor: drop 8 docker role params that never change behaviour
- a76fdacc docs: rewrite README with professional layout and branding

## LinuxAid Release Version v1.8.4

### Features
- e0f73542 feat: add Ubuntu 26 (resolute) repo mirrors, bump linuxaid-cli to 1.9.1
- 78020c6d feat(openvox): let the agent decide the puppet environment

### Bug Fixes
- 23a93991 fix: show unused haproxy certificates

### Configuration Changes
- 67d4ad4e chore: clean the docs and removed unnecessary ones
- 8c21fd0d chore: update the git and deploy docs with key regeneration
- 6163eb1d chore: update git setup doc with light theme pictures

### Other Changes
- ea09cb16 Fix broken Dell DSU repo: retired version pin, http block, missing GPG keys

## LinuxAid Release Version v1.8.3

### Features
- e0ed0f93 feat: add rate limiting to the frontend acme for ddos protection
- 9a5b843f feat(s3): rename bucket_access fields to role/managed_by
- 6d45f331 feat(vncserver): add UseBlacklist option to config_defaults

### Bug Fixes
- a163600a fix(gitea): rotate backups even when the S3 upload fails
- 56521c3e fix: prevent no such acl error when all domains enforce https
- 9a818044 fix: remove obsolete knockout call from site.pp
- 49616da2 fix: set certificate renewal expiry_days as per haproxy 3.2
- bad0aef6 fix: replace haproxy fingerprint check with sha256sum
- 810337b3 fix: update haproxy dump script to fail hard after retry
- 1a2f612f fix(repo): correct rocky linux extras repo name and baseurl path

### Configuration Changes
- 015f6a81 chore(bug): change remote in release script again
- 4b1108be chore(bug): change remote in release script
- 4e00cbf8 chore: add customer linuxaid-config git and deploy doc
- 7016ad1d chore: update netbird client version to v0.76.0 with checksums
- 362f7d91 chore: update netbird client checksums for version 0.74.6

### Other Changes
- 50843643 Bump linuxaid-cli to 1.9.0
- 50138374 Bump linuxaid-cli to 1.8.0
- d5016dd4 Add role documentation for Mail Relay Host
- 6e8e50c2 Add role documentation for KubeAid, OpenVAS, GitLab CI Runner, and S3 Storage
- 332e6ab5 Update README index with supply chain security and v1.8.1 documentation links
- cb863611 refactor(s3): replace managed_by with structural owns model
- a5f6c3ef breaking: removed the knockout support cause its creating too much complexity to handle the parser since we have handle knockout at each lever with diff knockout identifier. Incase if you stumble on this, simply remove the key,element from the larger group and instead add it at per certname/tag if you wish
- d4bad638 Fixed the facter command to not fail
- e11c3942 Don't add the line to add role in obmondo when its opensource
- ea3bbd01 Fixed some refs to docs
- 71f00466 Added code of conduct in accordance with DPGA

## LinuxAid Release Version v1.8.2

### Bug Fixes
- bc4452d9 fix(repository): force repository_mirror_sync timer to activate under --noop
- 5515af03 fix: role::storage::s3 s3 service in docker compose and init policy script
- 51558019 fix: patched monitoring-based manifests to work properly with linuxaid_enc.rb

### Other Changes
- c01574ef add timeout variable in obmondo security exporter instead of hardcoded value
- 8e910539 monitoring: configure zfs exporter via appropriate packages
- 1525b211 added kubeaid role

## LinuxAid Release Version v1.8.1

### Features
- cf5f770a feat: support for read only roles in role::storage::s3
- 60d31222 feat: publish running slurm version for skew detection

### Bug Fixes
- c198beaf fix: correct netcat and vim package names for SUSE and RedHat
- 90c85aa7 fix(repository): exclude EFI,isolinux,images from rocky mirror, use CSV format for EXCLUDE
- ef86395b fix: enable certificate monitoring with acme for http only domains
- b7e63260 fix: restore SECTIONS template to master format
- a9304e15 fix: remove SECTIONS line from template
- ab054d6b fix: render SECTIONS as bash array instead of CSV string
- 1872ddcf fix: remove sections validation for RPM repos
- 8ab08e28 fix: validate sections against allowed list for RPM repos
- 862417ea fix: allow multiple sections for RPM repos (e.g. Rocky Linux BaseOS, AppStream, extras)
- 582ac5e5 fix: add Rocky Linux yum sections (BaseOS, AppStream, extras) to mirrors config

### Configuration Changes
- feff6d83 chore: update linuxaid-cli package v1.6.0 checksums

## LinuxAid Release Version v1.8.0

### Features
- 62695bf9 feat: add slurm package version locking support
- 7fc374f9 feat: add Rocky Linux support
- b6309e0d feat(vnc): add BlacklistThreshold=20 to VNC config defaults
- 4ccea4c1 feat(rsyslog): add log_address parameter with hiera support

### Bug Fixes
- 856fd8f5 fix: omit acme LE annotation for non-force_https crt-list entries
- 220af210 fix: generate certs for all domain groups regardless of force_https
- 83a2b226 fix: allow http backends for non-acme endpoints
- 94be057d fix: remove metric_relabel_configs from dns job

### Configuration Changes
- f2f0df7b chore: update linuxaid-cli versions with their checksums to latest tagged 1.5.0 version
- 620820ba chore: update netbird client versions with their checksums to latest tagged 0.72.4 version

### Other Changes
- 991d46d0 Update linuxaid_cli to v1.6.0

## LinuxAid Release Version v1.7.0

### Bug Fixes
- 3ee778db fix: conditionally use legacy rsyslog rate limiting directives
- 6a3b1428 fix: remove the custom encryption profile and update the existing intermediate profile with zero security
- 15479e38 fix: implement deep_merge for flexible cipher configurations
- aa8a9542 fix: improve ssl cipher compatibility for older clients
- 4a0c1892 fix: resolve haproxy 3.2 parsing error for allow_http acl
- 7101fb82 fix: Allow port 51820 in LinuxAid Netbird.

### Configuration Changes
- 985d38db chore: updated puppet-simplib module @fix-tmp_mounts-nil-mountpoints

### Other Changes
- 108bc98b Fixed a bug in gitlab runner
- 32014bac Added the slurm exporter
- b74d8b5f Added the role for relay host

## LinuxAid Release Version v1.6.3

### Features
- ba2cdd64 feat(sssd): add krb5_auth_timeout to domain type

### Bug Fixes
- 4e4d29ee fix(gitlab-runner): set global concurrent for shell runners

## LinuxAid Release Version v1.6.2

### Bug Fixes
- 77634d386 fix: update chrony config path based on OS family

### Other Changes
- 9fd206a1c Extend Eit_types::UserName pattern to support Samba @group syntax
- f0109d118 Fixed the logrotate failure due to file already exists error

## LinuxAid Release Version v1.6.1

### Features
- 9f9c2dac feat(wireguard): add default NAT masquerade rules for tunnels

### Bug Fixes
- 4955f598 fix(logrotate): use systemd scheduling for Suse15 to prevent duplicate rotations
- d0cdbcf0 fix: allow Ubuntu 24.x releases to trigger PPA installation
- 9b9fff63 fix(mailcow): guard netfilter-mailcow and acme-mailcow depends_on with $letsencrypt
- 1fd93c85 fix: cleanup haproxy when disabled

### Other Changes
- 67473512 Update the sssd status check service to wait for sssd to get ready first
- 9a99e2f4 add restart: unless-stopped to packagesign compose services
- fd205a74 Fix chrony config path from /etc/chrony.conf to /etc/chrony/chrony.conf

## LinuxAid Release Version v1.6.0

### Bug Fixes
- fe44fa93 fix(wireguard): enforce wg-quick provider for managed interfaces
- f2d2ca87 fix: declare systemd class before monitor to avoid duplicate Class[Systemd] on atat.enableit

### Other Changes
- 79e3c5ac Fix duplicate Service[nginx] declaration and dependency cycle
- 06764720 Ensure dnsmasq override directory exists before managing unit file
- 9d77b97a Ensure sssd override directory exists and enforce resource ordering

## LinuxAid Release Version v1.5.9

### Bug Fixes
- b73d8a4e fix: align puppet configuration with manual acme fixes
- f56757e5 fix: resolve dependency cycle between native_acme and basic_config
- e898186a fix: resolve syntax error in native_acme manifest map block
- 86c4eaaf fix: handle missing obmondo fact gracefully in publicip
- c5c6406c fix: replace deprecated uniq function with unique
- 5f842622 fix: correctly assemble domain-specific dummy SSL certificates
- 46fbc3ae fix: cast disable_ipv6 boolean to string for sysctl
- 1129245e fix: resolve config validation race condition
- 2d82f589 fix: resolve apt install error for haproxy 3.x
- 71303143 fix: remove reference of /etc/ssl/private from dummy cert for haproxy
- b748ac90 fix(catalog-diff): drop duplicate docker.sock mount in workflow

### Configuration Changes
- 0835d8c9 chore: remove systemd drop-in configuration validation
- 8fb120e4 chore: increase cert persistence frequency to 30 minutes
- b01aecd4 chore: update linuxaid-cli version to v1.5.0
- 2de29da7 chore(catalog-diff): migrate all catalog-diff tooling to catalogdiff-ci

### Other Changes
- c75375bb updated the dump cert script
- ae63e064 refactor: simplify dump-certs.timer ExecStart to direct script call
- f11d7976 refactor: gate vbernat PPA on Ubuntu 24.04 only
- c5e0a5f5 refactor: colocate dump-certs persistence with native_acme
- d3fa6ceb refactor: switch HAProxy 3.x ACME to native crt-list flow
- a42ca7ca ci(catalog-diff): run catalogdiff diff on PRs that touch Puppet code
- 1a4e42c4 add cron to delete snapshot from package-sign after 60 days

## LinuxAid Release Version v1.5.8

### Features
- 97e5ca40 feat(gitlab-ci-runner): add shell and multiple docker runner support
- 183fcac2 feat(logrotate): add /var/log/syslog to rotation list
- 0b6a3dbc feat: improve catalog-diff with SSH facts, kube context support, and multiple output formats
- 1c41ab3a feat(linuxaid-cli): add SECURITY_EXPORTER_URL to env file

### Bug Fixes
- 9b3c998d fix: remove duplicate Package[socat] declaration in eit_haproxy

### Configuration Changes
- 5d6ab77b chore(prometheus): set 30m scrape interval for security exporter job

### Other Changes
- cf996c3b Added the functionality to install conda forge packages
- ba2a2700 Upate Linuxaid-cli package version to 1.4.0
- 4bb4aa1b Updated the mailcow type
- 2ec9258c Updated the mailcow template based on latest version
- 2391c561 Upgrade cadvisor docker image
- f78f6eab Fix wireguard_exporter metrics collection
- 83c4b94e doc: fix comparisons filename
- 9bff9226 Enhance Splunk forwarder setup with user, group and ACL configuration

## LinuxAid Release Version v1.5.7

### Bug Fixes
- 784c23d73 fix(docs): correct SELinux anchor links after namespace change
- 837dffd63 fix: Replaced profile::system::systemd with common::system::systemd so that systemd parameters are sourced from the common class

### Other Changes
- 786b1b89f Add openvas module v0.0.2
- 7b3a3f998 Added splunk add ons
- 25639ca3f Updated the network wait online for bonded interace
- 2d37c1af2 use group adm for ubuntu-24 for logrotate
- 306349ad3 Added the support to add splunk add-ons
- 64ebd8d8e Added a support to provide thinlinc license source path
- 06e45c7a7 doc: fix email markdown
- 0558fb9ed add: noop_value and ensure for jumphost
- ed00bcc87 updating  the class name form common::setup::obmondo_admin to common::system::obmondo_admin

## LinuxAid Release Version v1.5.6

### Bug Fixes
- c23177b1 fix: update extra options and remove stale dropin
- 96f51a08 fix: update deprecated fields

### Configuration Changes
- d0fe9d78 chore: pin puppet-openvas module @v0.0.1

### Other Changes
- 5c861d05 gitea-backup: fix perform_local_backup_rotation func to only look at gitea-dump-* files

## LinuxAid Release Version v1.5.5

### Bug Fixes
- 22bb13b7 fix(security): correct exporter config — timeout, field name, CA

### Configuration Changes
- d4c105d0 chore(fix): changed the response key name, based on latest changes in api

### Other Changes
- ce05f82f Refactor Hiera namespaces to standardize system lookups
- c236ae6b refactor: move profile::certs to profile::system::certs namespace
- ffbe858a Update enableit modules dependencies and metadata
- d3f7bb54 Change disabled_services data values from Hash to Array in hiera file to fix CI
- 3ffa7e9c Remove Redmine module

## LinuxAid Release Version v1.5.4

### Bug Fixes
- 9361696f fix: nil safety for linuxaid_tag in ENC and add ENC documentation
- 53fb30a7 fix: handle linuxaid-tag for branch and tags

### Other Changes
- 349fb9f8 ci: update docstring ci to v0.1.0
- 0d4cc16e refactor: replace common::services::systemd with systemd::unit_file
- c9babc2f Fix typo in openvmtools class name
- 5a819ebf update security exporter to use Vuls server config

## LinuxAid Release Version v1.5.3

### Bug Fixes
- 9747c6f1 fix: remove cron_jobs param since it's not being referenced anywhere
- 39622c49 fix: skip rsyslog if facter is unset
- 2e7974dc fix(haproxy): gate HAProxy 3.x to Ubuntu 24.04+ only
- edb97336 fix: replace dummy cert creation with snake oil

## LinuxAid Release Version v1.5.2

### Features
- 52de8329 feat(pgsql): add support for scram-sha-256 in pg_hba type
- 5b82a076 feat: add memory, processors, and network_primary_ip facts to e2e agents
- 9747bc3a feat: enable full_host_management globally, monitor per-agent, and simplify catalog-diff
- b13b1fed feat: improve e2e catalog-diff with JSON output formatting

### Bug Fixes
- bc855963 fix: add early return to all exporter classes when disabled
- 44cb6a4b fix: skip dellhw exporter class when disabled to avoid missing service reference
- dbca9b35 fix: use correct timer unit names for dnf service masking on RedHat
- ba9f032d fix: use facts-based init_style in all prometheus exporters
- d58927ba fix: treat octocatalog-diff exit code 2 as success in CI
- ede10753 fix: add grub parameter types for type safety
- cd981e21 fix: add missing e2e facts for ubuntu2404 motd template
- 846c3399 fix: resolve puppet catalog compilation errors
- 165d4e85 fix: update common::system class list and remove duplicate services block
- 8ebe709c fix: move tmux and bash files from convenience/ to system/utility/
- 1e7ebc87 fix: e2e agent grub parameters use hash format with ensure/value keys
- d19907e7 fix: e2e catalog-diff - rename certnames to .e2etesting and add missing facts
- e2ed82cd fix: added the certname key at the ENC level, so we dont have to read from the fact
- a35a0aec fix: removed the extra test certname
- ec809ab1 fix: handle linuxaid tag nil check in puppet enc
- 6e4e6d5b fix: profile::system is not anymore, the underlying class is handled in the common module
- 2c8ebbff fix(lint): resolve autoloader_layout errors and introduce profile::collector namespace
- 21b35d6d fix: we dont need to notify, cause update and run-openvox are cron, which does not need to be notified again and again
- 389a1d9b fix: lets all the subclass noop value set to undef as a default, and let it overwritten by the resource/upstream class calling it
- 3fff899e fix: moved profile openvox to profile system openvox
- e02f81a9 fix: changed the hiera key in the release script, so it udpates the hiera with the new tag
- 9c9522fe fix: removed groups from 3rd layer in common module
- e2a46a74 fix: removed the services, and migrated to upstream systemd module and removed deprecated initstyle
- 41b91c95 fix: moved the mysql code from db class to db::mysql
- 5a1208a0 fix: removed the obsolete elk role, since we already have elasticsearch db role, and moved the logging role for journald remote under monitor group
- d455d37d fix: moved to monitor from monitoring in common class
- 3f72352b fix: removed virtualization class and moved the openvmtools into software and the required changes as per the structure
- 8a9a6c92 fix: moved the common::systemd::timer to functions::systemd_timer

### Configuration Changes
- 959dc786 chore: added puppet-puppetlabs-yumrepo_core module v3.0.1
- 15db223c chore: remove unused empty upstream modules
- d1676e70 chore(fix): moved from user_security to user_management
- 17248f24 chore(doc): puppet string doc fixes
- c1071251 chore(lint): fix
- 507ec046 chore(fix): changed the class name as per new structure for openvox and obmondo_admin
- eaec0a3b chore: removed **extras** layer in common and moved it into software chore: moved the security into system layer in common
- 69988a48 chore: removed the common::devices, since its obsolete
- f4960f61 chore: removed unused mkdir_pp function
- 51b343db chore(doc): Update changelog

### Other Changes
- a10de4fd docs: add OpenVAS (Greenbone) setup and usage guide
- 1d35b34c Split e2e catalog-diff CI jobs by role for visual grouping
- 45d5683d Add eyaml support to e2e catalog-diff
- 9e137f7e Add e2e catalog-diff CI with Docker container jobs
- 0e7be4be Add Docker-based octocatalog-diff setup for CI catalog diffing
- d19c7195 Fix: use splunkfwd user for SplunkForwarder service management because /opt/splunkforwarder is owned by splunkfwd
- 65e5cecd rotate slurmd logs only hourly base and maxsize to 1G
- 4c3669a7 remove comment from monitor/types/*
- 1a9c0873 Replace . with _ in environment
- 48ded0fe Refactor common class: move mail, jumphost, and service management
- 17d035fd Fixed the class names
- e14124a7 common::convenience was changed to common::system::utilities
- 4a00ee8c common::cron is now common::system::cron
- 39ee8f3d refactor: remove profile::system inheritance and reorganize defaults
- 59283a08 refactor: reorganize manifest namespacing to reflect module groupings
- 7ae19336 breaking changes: moved all the hiera key as per current structure and changed the structure as well in the common module
- 2f135345 breaking fix: moved the selinux into system::security
- a8722307 breaking: moved the whole common module structure into layered structure based on UX we decided internally by Obmondo
- c590084e moved the profile mysql to profile::db::mysql
- 7c18fd3c Rotate slurm hours every hour and when it reaches 1GB
- beadce6c Set Puppet ENC environment from linuxaid_tag

## LinuxAid Release Version v1.5.1

No changes in this release.
## LinuxAid Release Version v1.5.1

### Features
- b9195d47 feat: add acme support for haproxy 3
- bd16f65f feat: add haproxy 3

### Bug Fixes
- 1e32716a fix: auto-enable native ACME for 3.x on Noble and add ACME CA/timer flow with other fixes
- 04cd9c2b fix: address lint issues for puppet strings docs
- 463d539f fix: handle immediate scheduling of certificate renewals
- 32a26417 fix: handle rejected domains in the Native acme monitoring loop
- af20c7ac fix: address the formatting lint issues
- 09f48dec fix: handle configuration conflict and the unintended certbot execution
- 5f141b7e fix: write the automated renewed certificates from memory to disk via cron script
- 6e7ddfa8 fix: handle certificate issuing for multiple group of domains
- 4fa62a38 fix: handle unknown service name error for haproxy challenge response
- e8782a71 fix: remove dependency on extra variables for version and use the existing one
- b70f4fe7 fix: handle setting config version when a git directory for a repo exists
- b1b6f21f fix extra_options parameter while passing undef
- c4f72e72 fix: remove unwanted 'main' component from kubernetes apt repo

### Other Changes
- c9981f7e Fixed the logrotate rule
- 8e4bc737 Rotate slurmd logs

## LinuxAid Release Version v1.4.9

### Bug Fixes
- 4922c379b fix: ensures creation of log directory before installing netbird for openwrt systems
- 5c1b97a0d fix: handle non existence of extra opts in haproxy configs

### Configuration Changes
- 60df9a13b chore: update netbird client version and checksum to v0.65.1
- a3878e616 chore: set the hostname via env var when installing netbird

### Other Changes
- 858e5a73b Revert "Merge pull request 'Add --volumes to Docker system prune cron job to clean unused volumes' (#1456) from volumes into master"

## LinuxAid Release Version v1.4.9

### Bug Fixes
- 4922c379b fix: ensures creation of log directory before installing netbird for openwrt systems
- 5c1b97a0d fix: handle non existence of extra opts in haproxy configs

### Configuration Changes
- 60df9a13b chore: update netbird client version and checksum to v0.65.1
- a3878e616 chore: set the hostname via env var when installing netbird

### Other Changes
- 858e5a73b Revert "Merge pull request 'Add --volumes to Docker system prune cron job to clean unused volumes' (#1456) from volumes into master"

## LinuxAid Release Version v1.4.8

### Bug Fixes
- fc74c59d fix: apache vhost can have any string, but the underlying domains needs to be fqdn, since its useful incase the entry is common in tags hiera

## LinuxAid Release Version v1.4.7

### Bug Fixes
- be75e8f7 fix: underlying profile input data type were too broad, so limited those to fqdn input only and added domain monitoring for phpfpm role

## LinuxAid Release Version v1.4.6

### Bug Fixes
- b5b66dad fix: allow metrics which matches the certname, this is required to allow nodes like blackbox exporter nodes to send the metrics to the upstream prom server, since the exported resource have a diff certname and it wont match the node certname, which is correct
- cf6744ea fix: include node name when setting up netbird
- 75c18660 fix: added a strict check on target give for blackbox that it needs to be a https url and handle resource naming
- 62b9fafa fix: created domain and url label for blackbox exporter, so we match exactly on the threshold record label, since it had only domain, we could have added url in the threshold record, but domains sound fine to read and understand and url is easy to showcase the actual url, since some url has some endpoints too
- ea5930b1 fix: let monitor::domains handle https url as well
- c18b95a3 fix: added back the httpurl type check for monitoring, since user can give url with some endpoints as well to monitor
- 8366faaa fix: domains is now just fqdn and fqdn:port
- 042b2959 fix(blackbox_exporter) allow TLS inspection to expose expired certificate metrics
- cac281e8 fix: install kmod-tun via package resource
- 2fe09956 fix(gitea-backup): add pre-run cleanup and simplify rotation logic

### Configuration Changes
- bfc5e3b0 chore: add doc for installing linuxaid on turris routers with netbird integration
- 32aee323 chore: address the yaml lint failures
- d3d0e9a6 chore: update openvox version to 8.24.2

### Other Changes
- d400a51e Add --volumes to Docker system prune cron job

## LinuxAid Release Version v1.4.5

### Bug Fixes
- 067471edf fix: handle turrisos multi-arch for netbird install
- 51301212b fix: handle regex match existence for raidcontrollers

### Configuration Changes
- 007109564 chore: move armv7l arch hiera config to turrisos with proper segregation and update netbird version
- c3df9279a chore: update the gitea workflow to accept harbor creds from org secrets

## LinuxAid Release Version v1.4.4

### Bug Fixes
- 9b815b584 fix: read db buffer pool and log file size from variables

### Configuration Changes
- 00fd9494a chore: basic auth is still used for tags endpoint, have asked the team to fix this
- 1f130300a chore(fix); removed the unwanted logic to figure out the func to talk to api and fallback to good old method and removed the basic auth as well, since its not used anymore
- ac5a6d43b chore: added puppet-subversion module 867e10c4611e5712d64e632cc9b8aedaf1499e39

## LinuxAid Release Version v1.4.3

### Configuration Changes
- dfc1d11b chore: update linuxaid-cli release version v1.2.0 with checksum

## LinuxAid Release Version v1.4.2

### Bug Fixes
- 73671d9a fix the bug for calling the facts for init_system and fix os family selector for linuxaid-cli package version

### Other Changes
- 0ff54dee ci: update linuxaid-ci image to v0.0.2, fix ci issues

## LinuxAid Release Version v1.4.1

### Features
- 2412fac1 feat: add support for installing linuxaid-cli from package and archive
- 70f8a629 feat: enable SSH key fingerprint logging for ISO 27001/NIS2 compliance

### Bug Fixes
- dc23a292 fix puppet string error in role::computing::slurm
- 7c28e256 fix: update realmd module to release e3bc94118397333121e0a7fc5c99b20a0fad1429
- f66032c2 fix linuxaid ci issues

### Configuration Changes
- 11d6b870 chore: update linuxaid-cli release version with checksum
- 9da5c7b8 chore: updated puppet-slurm module @8b1988aeeba726afe8fe1af67849b1a88b91a81e
- dd500581 chore: updated puppet-realmd module @b7ff74a47f9bff2fa29dc7fb2838b1f4a57f6f11

### Other Changes
- 420aa073 Updated linux aid comparison metrics acc to suggestions
- 61fc57f7 add puppet docstring ci
- 07706470 Enable slurm metrics
- 03ee3f6a add encrypt_params tag in puppet docstring
- c0ddff6a linuxaid-ci: fix NoMethodError in puppet classes
- df5fb03e add groups in puppet classes
- 8dd798e8 Adjust value to match apt::source class parameter

## LinuxAid Release Version v1.4.0

### Features
- 967474a9 feat: removed the bad exit in the release script and added a doc as well
- 00e708e0 feat: added a release script to and moved openvox env to common hiera

### Bug Fixes
- 102e2fff fix: goreleaser should read release note from a custom file

### Configuration Changes
- 8872737e chore: updated puppet-realmd module @30c2464d77c3b27ca127eb398c76179c9149876b
- c7c9182d chore: use Obmondo puppet-bind fork due to unmerged upstream security fix

### Other Changes
- 872ca37c Set gitea backup to 5 am
- dd07bd26 Prometheus 3.8.1-1 natively supports agent mode via --agent. Replaced deprecated --enable-feature=agent flag accordingly.
- d935a355 commit hash is not getting updated with script
- dff022df Added the monitor class for slurm for alerts
- 72f63ea7 Fixed the flag
- 000cc8e3 Updated the slurm exporter based on the new upstream exporter

