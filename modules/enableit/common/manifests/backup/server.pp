# @summary A backup server, which other servers push their backups to
#
# Add it to a server with role::storage::rustfs. An hourly job creates a bucket
# and a key that can only add files for each server in `clients`, checks new
# backups and copies them offsite (common::backup::offsite), and removes old
# ones. A backup that is not offsite yet is not removed.
#
# See docs/guides/backup-server.md for the setup and how to restore.
#
# @param enable Whether this is a backup server. Defaults to false.
#
# @param clients The servers that push here, by bucket name, with the key each of them uses in common::backup::push.
#
# @param retention Days to keep the backups on this server.
#
# @param keep Number of backups of each server that are kept however old they are.
#
# @param endpoint The S3 endpoint URL of rustfs on this server.
#
# @param work_dir Directory for the backup that is being copied offsite. It needs room for the biggest one.
#
# @param encrypt_params The list of params, which needs to be encrypted
#
# @groups general enable, clients, encrypt_params
#
# @groups retention retention, keep
#
# @groups storage endpoint, work_dir
#
# @encrypt_params clients.*.secret_access_key
#
class common::backup::server (
  Boolean                    $enable         = false,
  Eit_types::Backup_clients  $clients        = {},
  Eit_types::Duration::Days  $retention      = 30,
  Integer[1]                 $keep           = 3,
  Stdlib::HTTPUrl            $endpoint       = 'http://127.0.0.1:9000',
  Stdlib::Absolutepath       $work_dir       = '/var/lib/obmondo-backup-server',
  Eit_types::Encrypt::Params $encrypt_params = ['clients.*.secret_access_key'],
) {
  $_keys = $clients.map |$_bucket, $client| { $client['access_key_id'] }
  confine($enable, $_keys.unique.size != $_keys.size, 'every server in `clients` needs its own `access_key_id`')

  include common::backup::offsite

  if $enable {
    include common::backup::offsite_upload
    contain common::backup::aws_cli
    stdlib::ensure_packages(['curl', 'jq'])

    $_rustfs_key = lookup('role::storage::rustfs::access_key', Optional[String[1]], undef, undef)
    $_rustfs_secret = lookup('role::storage::rustfs::secret_key', Optional[String[1]], undef, undef)
    confine(!($_rustfs_key and $_rustfs_secret), 'a backup server needs `role::storage::rustfs::access_key` and `secret_key`')
    confine($_rustfs_key in $_keys, 'the key of rustfs itself cannot be used in `clients`')

    $_offsite = if $common::backup::offsite::enable {
      {
        'endpoint'          => $common::backup::offsite::endpoint,
        'bucket'            => $common::backup::offsite::bucket.regsubst('\As3://(.*)/\z', '\1'),
        'access_key_id'     => $common::backup::offsite::access_key_id,
        'secret_access_key' => $common::backup::offsite::secret_access_key,
        'retention'         => $common::backup::offsite::retention,
      }
    }
    $_config = {
      'server'    => {
        'endpoint'          => $endpoint,
        'access_key_id'     => $_rustfs_key,
        'secret_access_key' => $_rustfs_secret,
      },
      'offsite'   => $_offsite,
      'clients'   => $clients,
      'retention' => $retention,
      'keep'      => $keep,
      'work_dir'  => $work_dir,
    }
    $_content = Sensitive(stdlib::to_json_pretty($_config))

    file { $work_dir:
      ensure => directory,
      owner  => 'root',
      group  => 'root',
      mode   => '0700',
    }
  } else {
    $_content = undef
  }

  file { '/etc/obmondo/backup-server.json':
    ensure    => ensure_file($enable),
    owner     => 'root',
    group     => 'root',
    mode      => '0600',
    show_diff => false,
    content   => $_content,
  }

  file { '/opt/obmondo/bin/obmondo-backup-server':
    ensure => ensure_file($enable),
    owner  => 'root',
    group  => 'root',
    mode   => '0755',
    source => 'puppet:///modules/common/backup/obmondo-backup-server.sh',
  }

  $_timer = @(EOT)
    # THIS FILE IS MANAGED BY LINUXAID. CHANGES WILL BE LOST.
    [Unit]
    Description=Copy the received backups offsite and remove old ones

    [Install]
    WantedBy=timers.target

    [Timer]
    OnCalendar=hourly
    RandomizedDelaySec=15min
    | EOT

  # Copying a lot offsite over a slow line can take most of a day
  $_service = @(EOT)
    # THIS FILE IS MANAGED BY LINUXAID. CHANGES WILL BE LOST.
    [Unit]
    Description=Copy the received backups offsite and remove old ones
    Wants=network-online.target
    After=network-online.target docker.service

    [Service]
    Type=oneshot
    TimeoutStartSec=24h
    ExecStart=/opt/obmondo/bin/obmondo-backup-server
    | EOT

  systemd::timer { 'obmondo-backup-server.timer':
    ensure          => ensure_present($enable),
    timer_content   => $_timer,
    service_content => $_service,
    active          => $enable,
    enable          => $enable,
    require         => File['/opt/obmondo/bin/obmondo-backup-server', '/etc/obmondo/backup-server.json'],
  }
}
