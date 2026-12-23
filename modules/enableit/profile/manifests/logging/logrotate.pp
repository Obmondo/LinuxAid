# Manage logrotation
class profile::logging::logrotate (
  Eit_types::Common::Logging::Logrotate::Rules $rules       = $::common::logging::logrotate::rules,
  Hash                                         $adv_options = {},
  Eit_types::Noop_Value                        $noop_value  = $common::logging::logrotate::noop_value,

  Enum['cron', 'service'] $__scheduling_method = 'cron',
) {

  File {
    noop => $noop_value,
  }

  Package {
    noop => $noop_value,
  }

  # The condition should be that if we are using SUSE OS, the logrotate group must be set to root.
  if $facts['os']['family'] == 'Suse' {
    $logrotate_group = 'root'
  } else {
    $logrotate_group = 'adm'
  }

  $default_config = {
    dateext    => true,
    # Include epoch in suffix so multiple rotations on the same day do not
    # collide (e.g. SUSE-shipped /etc/logrotate.d/zypper, where the default
    # `-%Y%m%d` suffix causes "destination ... already exists, skipping rotation"
    # when a size-triggered rotation runs more than once per day).
    dateformat => '-%Y%m%d-%s',
    compress   => true,
    mail       => false,
    olddir     => undef,
    ifempty    => false,
  }

  $_adv_options = deep_merge($default_config, $adv_options)

  class { '::logrotate':
    ensure              => 'latest',
    noop                => $noop_value,
    purge_configdir     => false,
    config              => {
      # logrotate will complain loudly if the log dir is writable by groups
      # other than root. On Debian/Ubuntu rsyslog runs as `syslog` so we need to
      # make sure that this group is allowed to have write access to log
      # dir. See #2494ccb84a782cc7a194c4d8155d4433cdbb1734.
      su       => $::common::logging::logrotate::su,
      su_user  => 'root',
      su_group => $::common::logging::log_dir_group,
    } + $_adv_options,
      # Do it ourselves to be able to log rotation
      manage_cron_daily => false,
  }

  $rules.each |$_name, $_config| {
    logrotate::rule { $_name:
      noop => $noop_value,
      *    => $_config,
    }
  }

  # for ts to get timestamps into logrotate output
  package::install('moreutils')

  # handle the logrotate cron script ourselves so we can log what logrotate does
  # for debian there is systemctl logrotate job which causes duplicate run of logrotate on debian

  case $__scheduling_method {
    'cron': {
      cron::daily { 'logrotate':
        command     => '(logrotate /etc/logrotate.conf 2>&1) | ts | tee -a /var/log/logrotate.log',
        environment => [ 'PATH="/usr/sbin:/usr/bin:/sbin:/bin"' ],
      }
    }
    'service': {
      # Taken care by logrotate::rule
      $_logrotate_cron = ['/etc/cron.daily/logrotate', '/etc/cron.d/logrotate']

      $_logrotate_cron.each |$cron_file| {
        file { $cron_file:
          ensure => absent,
        }
      }

    }
    default: {
      fail("unmanaged scheduling method ${__scheduling_method}")
    }
  }

  # remove OS packaged logrotate cron job
  logrotate::rule { 'logrotate-log':
    ensure        => 'present',
    noop          => $noop_value,
    path          => '/var/log/logrotate.log',
    rotate_every  => 'month',
    rotate        => 6,
    compress      => true,
    delaycompress => true,
    missingok     => true,
  }

  logrotate::rule { 'rsyslog':
    ensure        => 'present',
    noop          => $noop_value,
    path          => [
      '/var/log/auth.log',
      '/var/log/cron',
      '/var/log/cron.log',
      '/var/log/daemon.log',
      '/var/log/debug',
      '/var/log/kern.log',
      '/var/log/lpr.log',
      '/var/log/mail.err',
      '/var/log/mail.info',
      '/var/log/mail.log',
      '/var/log/mail.warn',
      '/var/log/maillog',
      '/var/log/messages',
      '/var/log/secure',
      '/var/log/spooler',
      '/var/log/user.log',
      '/var/log/syslog',
    ],
    missingok     => true,
    sharedscripts => true,
    postrotate    => '/usr/bin/pkill -HUP rsyslogd',
    create        => true,
    create_owner  => 'root',
    create_group  => $logrotate_group,
    create_mode   => '0640',
  }

  # Distro rsyslog ships /etc/logrotate.d/syslog for the same files as the
  # rsyslog rule above; logrotate then fails with "duplicate log entry".
  # Package updates re-create it, so it must be removed on every run.
  logrotate::rule { 'syslog':
    ensure => 'absent',
    noop   => $noop_value,
  }

}
