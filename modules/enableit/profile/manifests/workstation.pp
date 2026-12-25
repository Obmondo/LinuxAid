# Endpoint settings for a laptop or desktop that somebody works on
class profile::workstation (
  Integer[1, 60]           $lock_after_minutes   = $role::workstation::developer::lock_after_minutes,
  Boolean                  $auto_updates         = $role::workstation::developer::auto_updates,
  Boolean                  $block_usb            = $role::workstation::developer::block_usb,
  Array[Eit_types::Usb_Id] $allow_usb_devices    = $role::workstation::developer::allow_usb_devices,
  Boolean                  $firewall             = $role::workstation::developer::firewall,
  Array[Stdlib::Port]      $allow_incoming_ports = $role::workstation::developer::allow_incoming_ports,
  Eit_types::Noop_Value    $noop_value           = $role::workstation::developer::noop_value,
) {

  $_os_family = $facts['os']['family']

  confine(!($_os_family in ['Debian', 'RedHat']), "${_os_family} is not supported for workstations")

  File {
    noop => $noop_value,
  }
  Package {
    noop => $noop_value,
  }
  Service {
    noop => $noop_value,
  }
  Exec {
    noop => $noop_value,
  }

  # Disk encryption can only be set up when the OS is installed, so report it instead of
  # managing it. The fact is also in PuppetDB, for checking every laptop at once.
  if $facts['root_encrypted'] == false {
    info { 'The root filesystem is not on an encrypted (LUKS) disk. Reinstall with disk encryption enabled.': }
  }

  ###############
  # Screen lock #
  ###############

  $_dconf_package = $_os_family ? {
    'Debian' => 'dconf-cli',
    default  => 'dconf',
  }

  package { $_dconf_package:
    ensure => present,
  }

  # RedHat ships this profile with the `local` database already in it
  if $_os_family == 'Debian' {
    file {
      default:
        owner   => 'root',
        group   => 'root',
        require => Package[$_dconf_package],
        ;

      '/etc/dconf/profile':
        ensure => directory,
        mode   => '0755',
        ;

      '/etc/dconf/profile/user':
        ensure  => file,
        mode    => '0644',
        content => "user-db:user\nsystem-db:local\n",
        ;
    }
  }

  file {
    default:
      owner   => 'root',
      group   => 'root',
      require => Package[$_dconf_package],
      ;

    ['/etc/dconf/db/local.d', '/etc/dconf/db/local.d/locks']:
      ensure => directory,
      mode   => '0755',
      ;

    '/etc/dconf/db/local.d/00-linuxaid-screen-lock':
      ensure  => file,
      mode    => '0644',
      content => @("EOT"),
        # THIS FILE IS MANAGED BY LINUXAID. CHANGES WILL BE LOST.
        [org/gnome/desktop/session]
        idle-delay=uint32 ${$lock_after_minutes * 60}

        [org/gnome/desktop/screensaver]
        lock-enabled=true
        lock-delay=uint32 0
        | EOT
      notify  => Exec['dconf update'],
      ;

    '/etc/dconf/db/local.d/locks/00-linuxaid-screen-lock':
      ensure  => file,
      mode    => '0644',
      content => @(EOT),
        /org/gnome/desktop/session/idle-delay
        /org/gnome/desktop/screensaver/lock-enabled
        /org/gnome/desktop/screensaver/lock-delay
        | EOT
      notify  => Exec['dconf update'],
      ;
  }

  exec { 'dconf update':
    path        => ['/usr/bin', '/bin'],
    refreshonly => true,
  }

  ###############
  # USB devices #
  ###############

  package { 'usbguard':
    ensure => ensure_present($block_usb),
  }

  if $block_usb {
    # Before the package: Debian starts the service on install, and without rules that blocks
    # the keyboard and mouse too.
    file {
      default:
        owner  => 'root',
        group  => 'root',
        before => Package['usbguard'],
        notify => Service['usbguard'],
        ;

      '/etc/usbguard':
        ensure => directory,
        mode   => '0755',
        ;

      '/etc/usbguard/usbguard-daemon.conf':
        ensure  => file,
        mode    => '0600',
        content => epp('profile/workstation/usbguard-daemon.conf.epp'),
        ;

      '/etc/usbguard/rules.conf':
        ensure  => file,
        mode    => '0600',
        content => epp('profile/workstation/usbguard-rules.conf.epp', {
          allow_usb_devices => $allow_usb_devices,
        }),
        ;
    }

    service { 'usbguard':
      ensure  => running,
      enable  => true,
      require => Package['usbguard'],
    }
  } else {
    # USBGuard told the kernel to refuse new devices, which would last until the next restart
    exec { 'allow new usb devices':
      command     => 'for hub in /sys/bus/usb/devices/usb*/authorized_default; do echo 1 > "$hub"; done',
      provider    => shell,
      refreshonly => true,
      subscribe   => Package['usbguard'],
    }
  }

  ############
  # Firewall #
  ############

  # common::network::firewall removes rules it doesn't know, which breaks Docker, VMs and VPN
  # clients. This adds a table of its own instead.
  $_firewall_rules = '/etc/linuxaid-firewall.nft'

  if $firewall {
    package { 'nftables':
      ensure => present,
      before => Service['linuxaid-firewall.service'],
    }
  }

  file { $_firewall_rules:
    ensure  => ensure_file($firewall),
    owner   => 'root',
    group   => 'root',
    mode    => '0644',
    content => epp('profile/workstation/firewall.nft.epp', {
      allow_incoming_ports => $allow_incoming_ports,
    }),
  }

  # Notify the service itself: in a --noop run, a notify to the unit_file below stops there
  File[$_firewall_rules] ~> Service['linuxaid-firewall.service']

  systemd::unit_file { 'linuxaid-firewall.service':
    ensure  => ensure_present($firewall),
    enable  => $firewall,
    active  => $firewall,
    noop    => $noop_value,
    content => @("EOT"),
      # THIS FILE IS MANAGED BY LINUXAID. CHANGES WILL BE LOST.
      [Unit]
      Description=Block incoming connections from Wi-Fi and wired networks
      DefaultDependencies=no
      After=local-fs.target
      Before=network-pre.target shutdown.target
      Wants=network-pre.target
      Conflicts=shutdown.target

      [Service]
      Type=oneshot
      RemainAfterExit=yes
      ExecStart=/usr/sbin/nft -f ${_firewall_rules}
      ExecReload=/usr/sbin/nft -f ${_firewall_rules}
      ExecStop=/usr/sbin/nft delete table inet linuxaid_workstation

      [Install]
      WantedBy=multi-user.target
      | EOT
  }

  #######################
  # Security monitoring #
  #######################

  # common::monitor only loads this together with server monitoring, which is off on a laptop
  if lookup('common::monitor::wazuh::enable', Boolean, undef, false) {
    include common::monitor::wazuh
  }

  ###########
  # Updates #
  ###########

  # linuxaid-cli system-update runs `reboot --force` after a kernel update, which would throw
  # away unsaved work. Remove its timer, in case the laptop had another role before.
  systemd::timer { 'obmondo-system-update.timer':
    ensure => absent,
    active => false,
    enable => false,
    noop   => $noop_value,
  }

  case $_os_family {
    'Debian': {
      # Ubuntu's and Debian's default config installs security updates and never reboots
      package { 'unattended-upgrades':
        ensure => ensure_present($auto_updates),
      }

      # linuxaid-install turns this off. It lets a running upgrade finish before a shutdown.
      if $auto_updates {
        service { 'unattended-upgrades':
          ensure  => running,
          enable  => true,
          require => Package['unattended-upgrades'],
        }
      }

      file { '/etc/apt/apt.conf.d/20auto-upgrades':
        ensure  => ensure_file($auto_updates),
        owner   => 'root',
        group   => 'root',
        mode    => '0644',
        content => @(EOT),
          // THIS FILE IS MANAGED BY LINUXAID. CHANGES WILL BE LOST.
          APT::Periodic::Update-Package-Lists "1";
          APT::Periodic::Unattended-Upgrade "1";
          | EOT
        require => Package['unattended-upgrades'],
      }
    }
    default: {
      package { 'dnf-automatic':
        ensure => ensure_present($auto_updates),
      }

      if $auto_updates {
        service { 'dnf-automatic-install.timer':
          ensure  => running,
          enable  => true,
          require => Package['dnf-automatic'],
        }
      }
    }
  }
}
