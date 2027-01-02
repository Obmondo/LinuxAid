# @summary Class for managing system updates
#
# @param manage Boolean - If true, removes unattended-upgrades (and yum-cron on RedHat), so only
# linuxaid-cli updates the system. On Debian/Ubuntu the package is purged, which also removes
# /etc/apt/apt.conf.d/20auto-upgrades, which makes apt's own daily job refresh the package lists.
# Other OS families (e.g. TurrisOS/opkg, SUSE/zypper) cannot purge, so the package is only
# removed there. Defaults to false.
#
# @param enable Boolean - If true, together with manage, sets up the obmondo-system-update timer
# (a cron job on sysvinit) that runs linuxaid-cli system-update. On TurrisOS it also turns off the
# router's own automatic updates, so updates and their restarts only happen in service windows. If
# false, neither is set up or touched. Defaults to false.
#
# @param noop_value Optional Boolean to perform no-op runs for testing. Defaults to false.
#
# @groups general manage, enable
#
# @groups noop noop_value
#
class common::system::updates (
  Boolean               $manage                 = false,
  Boolean               $enable                 = false,
  Eit_types::Noop_Value $noop_value             = undef,
) {
  if $manage {
    $repo_managed = lookup('common::system::repo::manage', Boolean, undef, true)
    $purge_settings = lookup('common::system::repo::purge', Boolean, undef, false)

    if $repo_managed {
      confine($enable, !$purge_settings, 'Automatic update is disabled, since all the repos are not managed by puppet, you can enable it via common::system::repo::purge: true') #lint:ignore:140chars
    }

    $_os_family = $facts['os']['family']

    File {
      noop => $noop_value,
    }
    Package {
      noop => $noop_value,
    }
    Service {
      noop => $noop_value,
    }

    # Only apt/dpkg needs a purge (it removes /etc/apt/apt.conf.d/20auto-upgrades); providers
    # without the 'purgeable' feature (opkg on TurrisOS, zypper on SUSE) fail on ensure => purged.
    $_package_ensure = $_os_family ? {
      'Debian' => 'purged',
      default  => 'absent',
    }

    package {
      delete_undef_values(
        [
          'unattended-upgrades',
          if $_os_family == 'RedHat' {
            'yum-cron'
          },
        ]
    ): ensure => $_package_ensure, }

    # Ensure the service is stopped and disabled on RedHat systems
    if $_os_family == 'RedHat' {
      service { 'yum-system-upgrade.service':
        ensure => 'stopped',
        enable => false,
      }
    }

    package { 'obmondo-system-update':
      ensure => absent,
      noop   => $noop_value,
    }

    file { '/etc/default/obmondo-update':
      ensure => absent,
      noop   => $noop_value,
    }

    # Set up the obmondo-system-update timer only with enable: true. With enable: false an
    # existing timer is left alone, e.g. on KubeAid nodes, where kubeaid-agent runs the
    # system updates.
    if $enable {
      if $facts['init_system'] == 'sysvinit' {
        # NOTE: sysvinit systems (like turrisos) get a cron job instead of a timer.
        cron { 'obmondo-system-update':
          ensure  => present,
          command => '/opt/obmondo/bin/linuxaid-cli system-update',
          user    => 'root',
          minute  => fqdn_rand(59, $facts['networking']['hostname']),
          hour    => '*',
          noop    => $noop_value,
        }

        # TurrisOS checks for updates every two hours and installs them right away. This only turns
        # off those runs, the pkgupdate that system-update runs does not read the setting.
        if $facts['os']['name'] == 'TurrisOS' {
          exec { 'disable turris automatic updates':
            command  => "uci set updater.autorun='autorun' && uci set updater.autorun.enable='0' && uci commit updater",
            unless   => "test \"$(uci -q get updater.autorun.enable)\" = '0'",
            path     => '/usr/sbin:/usr/bin:/sbin:/bin',
            provider => 'shell',
            noop     => $noop_value,
            require  => Cron['obmondo-system-update'],
          }
        }
      }

      if $facts['init_system'] == 'systemd' {
        # Change the upgrade service timer timing.
        $_minutes = fqdn_rand(30, $facts['networking']['hostname'])

        $_timer = @("EOT"/$n)
          # THIS FILE IS MANAGED BY OBMONDO. CHANGES WILL BE LOST.
          [Unit]
          Description=Obmondo System Update Timer
          Requires=obmondo-system-update.service
          [Timer]
          OnCalendar=*-*-* *:0/30:00
          RandomizedDelaySec=${_minutes}m
          | EOT

        $_service = @(EOT)
          # THIS FILE IS MANAGED BY OBMONDO. CHANGES WILL BE LOST.
          [Unit]
          Description=Obmondo System Update Service
          Wants=obmondo-system-update.timer
          [Service]
          Type=oneshot
          EnvironmentFile=-/etc/default/linuxaid-cli
          Environment="PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin:/opt/puppetlabs/bin:/opt/obmondo/bin"
          ExecStart=/opt/obmondo/bin/linuxaid-cli system-update
          | EOT

        systemd::timer { 'obmondo-system-update.timer':
          ensure          => present,
          timer_content   => $_timer,
          service_content => $_service,
          active          => true,
          enable          => true,
        }
      }
    }
  }
}
