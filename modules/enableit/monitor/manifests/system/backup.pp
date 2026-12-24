# @summary Class for monitoring backups
#
# monitor::system::backup::offsite fires when a backup copied offsite with
# obmondo-offsite-upload (common::backup::offsite_upload) has not succeeded
# for more than a day, for example because its timer stopped. Hosts without
# an offsite backup export no metric, so the alert never fires there.
#
# monitor::system::backup::push fires when no backup was copied to the backup
# server (common::backup::push) for more than a day.
#
# monitor::system::backup::db fires when the last database backup failed or none
# succeeded for more than a day. Hosts without a database backup export no metric.
#
# @param enable Enable or disable backup monitoring. Defaults to true.
#
# @param disable Optional Monitor::Disable to disable the monitor.
#
# @groups activation enable, disable
#
class monitor::system::backup (
  Boolean          $enable  = true,
  Monitor::Disable $disable = undef,
) {
  @@monitor::alert { "${title}::offsite":
    enable  => $enable,
    disable => $disable,
    tag     => $::trusted['certname'],
  }

  @@monitor::alert { "${title}::push":
    enable  => $enable,
    disable => $disable,
    tag     => $::trusted['certname'],
  }

  @@monitor::alert { "${title}::db":
    enable  => $enable,
    disable => $disable,
    tag     => $::trusted['certname'],
  }
}
