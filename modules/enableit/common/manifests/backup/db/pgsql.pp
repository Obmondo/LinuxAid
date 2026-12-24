# @summary Class for managing PostgreSQL backup configuration and overrides
#
# @param enable Boolean to enable or disable PostgreSQL backup. Defaults to the value of $common::backup::db::enable.
#
# @param backup_hour The hour of the day to perform backup (0-23). Defaults to the value of $common::backup::db::backup_hour.
#
# @param backup_user The user to run the backup as. Defaults to the value of $common::backup::db::backup_user.
#
# @param ignore_tables List of table names to ignore during backup. Defaults to the value of $common::backup::db::ignore_tables.
#
# @param dump_dir Optional path to the directory where backups will be stored. Defaults to the value of $common::backup::db::dump_dir.
#
# @param backup_retention Duration in days to retain backups. Defaults to the value of $common::backup::db::backup_retention.
#
# @groups general enable
#
# @groups authentication backup_user
#
# @groups schedule backup_hour
#
# @groups storage dump_dir
#
# @groups retention backup_retention, ignore_tables
#
class common::backup::db::pgsql (
  Boolean                    $enable           = $common::backup::db::enable,
  Integer[0,23]              $backup_hour      = $common::backup::db::backup_hour,
  Eit_types::SimpleString    $backup_user      = $common::backup::db::backup_user,
  Array[String]              $ignore_tables    = $common::backup::db::ignore_tables,
  Optional[Stdlib::Unixpath] $dump_dir         = $common::backup::db::dump_dir,
  Eit_types::Duration::Days  $backup_retention = $common::backup::db::backup_retention,
) {

  confine($enable, !$dump_dir,
          '`$dump_dir` must be set if backup is enabled')

  # TODO: We should check more assumptions - like if we have write access to
  # backup target location.. or perhaps just fix it ?

  $ensure = $enable ? {
    true  => 'present',
    false => 'absent',
  }
  $backup_script = '/usr/local/sbin/pgsql-dump-backup.sh'
  if $enable {
    file { $dump_dir:
      ensure => directory,
      owner  => $backup_user,
      mode   => '0755',
    }
    file { "${common::backup::conf_dir}/pgsql":
      ensure => directory,
    }
  }
  file { $backup_script:
    ensure => $ensure,
    source => 'puppet:///modules/profile/postgresql/pg-dump-backup.sh',
    mode   => '0555',
  }

  # The script runs as the backup user, which can't create files in the textfile
  # directory, so create it here and let the script overwrite it.
  $_metrics = lookup('common::monitor::exporter::node::enable', Boolean, undef, false)
  $_textfile_directory = lookup('common::monitor::exporter::node::textfile_directory', Stdlib::AbsolutePath)
  $_metrics_file = "${_textfile_directory}/pgsql_backup.prom"

  if $_metrics {
    file { $_metrics_file:
      ensure => ensure_file($enable),
      owner  => $backup_user,
      mode   => '0644',
    }
  }

  # NOTE: `ignore_tables` is handled by the script
  # backup user is `postgres` since that is the default user.
  cron::daily { 'backup_pgsql':
    ensure  => $ensure,
    minute  => fqdn_rand(60),
    hour    => $backup_hour,
    user    => $backup_user,
    command => $backup_script,
    require => File[$backup_script],
  }
  package::install([
    'bc',
    'xz',
  ])
  $env = {
    'KEEP_DAYS'           => $backup_retention,
    'BACKUP_DIR'          => $dump_dir,
    'PGSQL_IGNORE_TABLES' => $ignore_tables,
    'METRICS_FILE'        => if $_metrics { $_metrics_file } else { '' },
  }
  $env_file = "${common::backup::conf_dir}/pgsql/backup.env"
  functions::create_ini_file($env_file, $env, {
    # Declared by a function, so it does not get this class's tag by itself
    tag    => 'common::backup::db::pgsql',
    ensure => $enable ? {
      true    => 'present',
      default => 'absent',
    },
  })

  # Copies each good run to the backup server
  include common::backup::push
  $_push = $enable and $common::backup::push::enable

  file { '/opt/obmondo/bin/pgsql-backup-push':
    ensure  => ensure_file($_push),
    owner   => 'root',
    group   => 'root',
    mode    => '0755',
    content => epp('common/backup/pgsql-backup-push.sh.epp', {
      dump_dir    => $dump_dir,
      bucket      => $common::backup::push::bucket,
      endpoint    => $common::backup::push::endpoint,
      credentials => $common::backup::push::credentials_file,
    }),
  }

  # Hourly, so a backup server that was down is retried the same day. A run
  # without a new dump does nothing.
  $_timer = @(EOT)
    # THIS FILE IS MANAGED BY LINUXAID. CHANGES WILL BE LOST.
    [Unit]
    Description=Copy new postgres dumps to the backup server

    [Install]
    WantedBy=timers.target

    [Timer]
    OnCalendar=hourly
    RandomizedDelaySec=15min
    | EOT

  $_service = @(EOT)
    # THIS FILE IS MANAGED BY LINUXAID. CHANGES WILL BE LOST.
    [Unit]
    Description=Copy new postgres dumps to the backup server
    Wants=network-online.target
    After=network-online.target

    [Service]
    Type=oneshot
    TimeoutStartSec=6h
    ExecStart=/opt/obmondo/bin/pgsql-backup-push
    | EOT

  systemd::timer { 'pgsql-backup-push.timer':
    ensure          => ensure_present($_push),
    timer_content   => $_timer,
    service_content => $_service,
    active          => $_push,
    enable          => $_push,
    require         => [
      File['/opt/obmondo/bin/pgsql-backup-push'],
      Class['common::backup::push'],
    ],
  }
}
