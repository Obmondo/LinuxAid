# Endpoint settings for a laptop or desktop that somebody works on
class profile::workstation (
  Integer[1, 60]           $lock_after_minutes   = $role::workstation::developer::lock_after_minutes,
  Boolean                  $auto_updates         = $role::workstation::developer::auto_updates,
  Boolean                  $block_usb            = $role::workstation::developer::block_usb,
  Array[Eit_types::Usb_Id] $allow_usb_devices    = $role::workstation::developer::allow_usb_devices,
  Boolean                  $firewall             = $role::workstation::developer::firewall,
  Array[Stdlib::Port]      $allow_incoming_ports = $role::workstation::developer::allow_incoming_ports,
  Array[Stdlib::Fqdn]      $block_websites       = $role::workstation::developer::block_websites,
  Optional[String[1]]      $lock_laptop          = $role::workstation::developer::lock_laptop,
  Optional[String[1]]      $clear_files          = $role::workstation::developer::clear_files,
  Boolean                  $obmondo_tools        = $role::workstation::developer::obmondo_tools,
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

  ############
  # Websites #
  ############

  # Chrome reads every file in its policy directory, so this adds a file of its own. Firefox, also
  # Ubuntu's snap, reads only /etc/firefox/policies/policies.json, so this manages that whole file.
  $_block_websites = !$block_websites.empty

  if $_block_websites {
    file { ['/etc/opt/chrome', '/etc/opt/chrome/policies', '/etc/opt/chrome/policies/managed', '/etc/firefox', '/etc/firefox/policies']:
      ensure => directory,
      owner  => 'root',
      group  => 'root',
      mode   => '0755',
    }
  }

  file {
    default:
      owner => 'root',
      group => 'root',
      mode  => '0644',
      ;

    # A domain blocks its subdomains too
    '/etc/opt/chrome/policies/managed/linuxaid-block-websites.json':
      ensure  => ensure_file($_block_websites),
      content => stdlib::to_json_pretty({ 'URLBlocklist' => $block_websites }),
      ;

    # *.example.com matches example.com too
    '/etc/firefox/policies/policies.json':
      ensure  => ensure_file($_block_websites),
      content => stdlib::to_json_pretty({
        'policies' => {
          'WebsiteFilter' => {
            'Block' => $block_websites.map |$_domain| { "*://*.${_domain}/*" },
          },
        },
      }),
      ;
  }

  ###############
  # Lock laptop #
  ###############

  # For a misplaced laptop: lock human accounts (password + account expiry, blocking SSH keys
  # and fingerprint logins too) and terminate their sessions without deleting files. Only this
  # laptop's own certname turns it on. Removing it restores the accounts to their prior state.
  if $lock_laptop == $trusted['certname'] {
    exec { 'lock the users\' accounts':
      command   => @(EOT),
        set -u
        lock_state=/var/lib/linuxaid-locked-users
        umask 077
        touch "$lock_state"
        getent passwd | awk -F: '$3 >= 1000 && $3 < 60000 && $6 ~ /^\/home\/[^\/]+$/ { print $1 }' |
        while read -r user; do
          shadow=$(getent shadow "$user" || true)
          pass=$(printf '%s' "$shadow" | awk -F: '{print $2}')
          exp=$(printf '%s' "$shadow" | awk -F: '{print $8}')
          if ! awk -F: -v u="$user" '$1 == u { found=1 } END { exit !found }' "$lock_state"; then
            case "$pass" in
              !*|'*'*)
                printf '%s:1:%s\n' "$user" "$exp" >> "$lock_state"
                usermod -e 1 "$user"
                ;;
              *)
                printf '%s:0:%s\n' "$user" "$exp" >> "$lock_state"
                usermod -L -e 1 "$user"
                ;;
            esac
          else
            # Re-enforce in case the account was unlocked locally while lock_laptop is still set
            case "$pass" in
              !*|'*'*) [ "$exp" = '1' ] || usermod -e 1 "$user" ;;
              *)       usermod -L -e 1 "$user" ;;
            esac
          fi
          loginctl terminate-user "$user" 2>/dev/null || true
        done
        | EOT
      unless    => @(EOT),
        lock_state=/var/lib/linuxaid-locked-users
        test -f "$lock_state" || exit 1
        getent passwd | awk -F: '$3 >= 1000 && $3 < 60000 && $6 ~ /^\/home\/[^\/]+$/ { print $1 }' |
        while read -r user; do
          awk -F: -v u="$user" '$1 == u { found=1 } END { exit !found }' "$lock_state" || exit 1
          shadow=$(getent shadow "$user" || true)
          pass=$(printf '%s' "$shadow" | awk -F: '{print $2}')
          exp=$(printf '%s' "$shadow" | awk -F: '{print $8}')
          case "$pass" in
            !*|'*'*) ;;
            *) exit 1 ;;
          esac
          [ "$exp" = '1' ] || exit 1
          if loginctl list-users --no-legend 2>/dev/null | awk '{print $2}' | grep -qx "$user"; then
            exit 1
          fi
        done
        | EOT
      provider  => shell,
      path      => ['/usr/bin', '/bin', '/usr/sbin', '/sbin'],
      logoutput => true,
    }
  } elsif $lock_laptop {
    warning("lock_laptop is ${lock_laptop}, not this laptop's certname ${trusted['certname']}, so no accounts are locked")
  } else {
    exec { 'unlock the users\' accounts':
      command   => @(EOT),
        lock_state=/var/lib/linuxaid-locked-users
        while IFS=: read -r user had_lock prev_exp; do
          [ -n "$user" ] || continue
          id "$user" >/dev/null 2>&1 || continue
          if [ "$had_lock" = '0' ]; then
            usermod -U -e "$prev_exp" "$user"
          else
            usermod -e "$prev_exp" "$user"
          fi
        done < "$lock_state"
        rm -f "$lock_state"
        | EOT
      onlyif    => 'test -f /var/lib/linuxaid-locked-users',
      provider  => shell,
      path      => ['/usr/bin', '/bin', '/usr/sbin', '/sbin'],
      logoutput => true,
    }
  }

  ###############
  # Clear files #
  ###############

  # For a lost or stolen laptop: log the users out and delete their files, in their home
  # directories, root's, the temporary directories and Docker. Only this laptop's own
  # certname turns it on, so a value copied into another laptop's agents file does nothing
  # there.
  if $clear_files == $trusted['certname'] {
    exec { 'clear the users\' files':
      command   => @(EOT),
        getent passwd | awk -F: '$3 >= 1000 && $3 < 60000 && $6 ~ /^\/home\/[^\/]+$/ { print $1, $6 }' |
        while read -r user home; do
          loginctl terminate-user "$user" 2>/dev/null
          find "$home" -mindepth 1 -delete
        done
        find /root -mindepth 1 -delete
        # Keep the sockets of the login screen and the services' private directories
        find /tmp /var/tmp -mindepth 1 -maxdepth 1 ! -name '.*-unix' ! -name 'systemd-private-*' -exec rm -rf {} +
        if command -v docker >/dev/null; then
          docker ps -aq | xargs -r docker rm -f
          docker system prune --all --volumes --force
          # Named volumes too. Docker before 23.0 has no --all and removes them in the prune above.
          docker volume prune --all --force 2>/dev/null || true
        fi
        | EOT
      provider  => shell,
      path      => ['/usr/bin', '/bin', '/usr/sbin', '/sbin'],
      logoutput => true,
    }
  } elsif $clear_files {
    warning("clear_files is ${clear_files}, not this laptop's certname ${trusted['certname']}, so no files are deleted")
  }

  #######################
  # Security monitoring #
  #######################

  # common::monitor only loads this together with server monitoring, which is off on a laptop
  if lookup('common::monitor::wazuh::enable', Boolean, undef, false) {
    include common::monitor::wazuh
  }

  ###################
  # Obmondo's tools #
  ###################

  # Off: none of them are installed. Turning it off later leaves them installed.
  if $obmondo_tools {
    contain profile::workstation::obmondo_tools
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
