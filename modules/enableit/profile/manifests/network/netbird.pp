# Netbird Client Setup
# Servers runs on atat

# @summary Class for managing Netbird Agent
#
# @param setup_key The setup key used for authentication.
#
# @param enable Boolean to enable or disable the Netbird agent. Defaults to false.
#
# @param noop_value Eit_types::Noop_Value to enable no-operation mode.
#
# @param server The HTTPS URL of the Netbird server. Defaults to 'https://netbird.obmondo.com:443'.
#
# @param version
#   The Netbird version to install. The default is the type Eit_types::Version.
#   Link to netbird client releases page: https://github.com/netbirdio/netbird/releases
#
# @example Valid Netbird client version
#   version = "0.85.0"
#
# @param wireguard_port
#   Optional UDP port for mesh WireGuard firewall rule; undef skips the rule (see common::network::netbird).
#
# @param lan_masquerade
#   TurrisOS only. Masquerade the router's LAN into the mesh and let mesh peers reach the LAN
#   through fw4 (see common::network::netbird).
#
class profile::network::netbird (
  Boolean                 $enable         = $common::network::netbird::enable,
  Eit_types::Noop_Value   $noop_value     = $common::network::netbird::noop_value,
  String                  $setup_key      = $common::network::netbird::setup_key,
  Stdlib::HTTPSUrl        $server         = $common::network::netbird::server,
  Eit_types::Version      $version        = $common::network::netbird::version,
  Optional[Stdlib::Port]  $wireguard_port = $common::network::netbird::wireguard_port,
  Boolean                 $lan_masquerade = $common::network::netbird::lan_masquerade,
) {
  # Include archive module for download capabilities
  include archive

  $_installed_netbird_version = $facts['netbird_client_version']
  $_os_name                   = $facts['os']['name']
  $_kernel                    = $facts['kernel'].downcase
  $_node_name                 = functions::split_certname($::obmondo['certname'])['node_name']

  # Install NetBird service
  if $enable {
    $_checksum = lookup('common::network::netbird::checksums')

    # NOTE: There are few TurrisOS routers which run on armv7l architecture.
    # However, netbird officially don't release armv7, but armv6 binaries.
    # Coincidentally, we tested the armv6 netbird binaries run perfectly fine.
    # Hence, we're using that in this case.
    $_arch = profile::arch() == 'armv7' ? {
      true    => 'armv6',
      default => profile::arch(),
    }

    if $_os_name == 'TurrisOS' {
      package { ['kmod-tun', 'kmod-wireguard', 'wireguard-tools']:
        ensure => ensure_present($enable),
        before => Service['netbird'],
        noop   => $noop_value,
      }

      # Create log directory for TurrisOS/OpenWRT as it is tmpfs and often missing
      file { '/var/log/netbird':
        ensure => directory,
        owner  => 'root',
        group  => 'root',
        mode   => '0755',
        before => Service['netbird'],
        noop   => $noop_value,
      }
    }

    # Download and extract NetBird binary from GitHub releases
    if $_installed_netbird_version != $version {
      archive { 'netbird':
        ensure        => ensure_present($enable),
        source        => "https://github.com/netbirdio/netbird/releases/download/v${version}/netbird_${version}_${_kernel}_${_arch}.tar.gz",
        extract       => true,
        path          => "/tmp/netbird_${version}_${_kernel}_${_arch}.tar.gz",
        extract_path  => '/usr/bin',
        checksum      => $_checksum[$version],
        checksum_type => 'sha256',
        cleanup       => true,
        user          => 'root',
        group         => 'root',
        noop          => $noop_value,
        notify        => Exec['netbird_service_install'],
      }

      # creates sysvinit script for OpenWRT
      $_service_file = $facts['init_system'] ? {
        'sysvinit' => '/etc/init.d/netbird',
        default => '/etc/systemd/system/netbird.service',
      }

      exec { 'netbird_service_install':
        command => 'netbird service install',
        path    => '/usr/bin:/usr/sbin:/bin:/sbin',
        creates => $_service_file,
        noop    => $noop_value,
        notify  => Service['netbird'],
      }

      if $facts['init_system'] == 'systemd' {
        Exec <| tag == 'systemd-netbird.service-systemctl-daemon-reload' |> {
          noop => $noop_value,
          subscribe => Exec['netbird_service_install'],
        }
      }
    }

    exec { 'netbird_up':
      command     => 'netbird up',
      noop        => $noop_value,
      path        => '/usr/bin:/usr/sbin:/bin:/sbin',
      environment => [
        "NB_SETUP_KEY=${setup_key}",
        "NB_MANAGEMENT_URL=${server}",
        "NB_HOSTNAME=${_node_name}",
      ],
      unless      => "netbird status -d | grep -i 'Management: Connected'",
      require     => Service['netbird'],
    }
  }

  service { 'netbird':
    ensure => ensure_service($enable),
    enable => $enable,
    noop   => $noop_value,
    notify => Exec['netbird_up'],
  }

  if $_os_name != 'TurrisOS' {
    if $wireguard_port {
      firewall { '100 allow netbird wireguard inbound':
        ensure => ensure_present($enable),
        chain  => 'INPUT',
        proto  => 'udp',
        dport  => $wireguard_port,
        jump   => 'ACCEPT',
        noop   => $noop_value,
      }
    }

    firewall { '100 netbird postrouting masquerade':
      ensure   => ensure_present($enable and $lan_masquerade),
      chain    => 'POSTROUTING',
      table    => 'nat',
      outiface => 'wt0',
      jump     => 'MASQUERADE',
      noop     => $noop_value,
    }
  }

  # fw4 loads /etc/nftables.d/*.nft into its own table on every start and reload
  if $_os_name == 'TurrisOS' {
    # NAT only rewrites addresses; whether mesh traffic may cross the router is decided by the
    # forward filter below.
    $_nft_chains = @(EOT)
      chain netbird_srcnat {
        type nat hook postrouting priority srcnat; policy accept;
        oifname "wt0" meta nfproto ipv4 masquerade
        iifname "wt0" meta nfproto ipv4 masquerade
      }

      chain netbird_mssfix {
        type filter hook forward priority mangle; policy accept;
        iifname "wt0" tcp flags syn tcp option maxseg size set rt mtu
        oifname "wt0" tcp flags syn tcp option maxseg size set rt mtu
      }
      | EOT

    # A broken include would stop fw4 from loading at boot
    $_nft_check = @(EOT)
      /bin/sh -c '{ echo "table inet netbird_check {"; echo "include \"%\""; echo "}"; } | /usr/sbin/nft -c -f /dev/stdin'
      |- EOT

    file { '/etc/nftables.d/20-netbird-masquerade.nft':
      ensure       => ensure_file($enable and $lan_masquerade),
      owner        => 'root',
      group        => 'root',
      mode         => '0644',
      content      => $_nft_chains,
      validate_cmd => $_nft_check,
      noop         => $noop_value,
      notify       => Service['firewall'],
    }

    # wt0 is in no fw4 zone, so mesh -> LAN traffic falls through to fw4's global forward policy
    # (REJECT by default), while LAN -> mesh passes via the lan zone's ACCEPT. An accept in another
    # base chain can't override fw4's reject, so fw4 includes these rules at the top of its own
    # forward chain.
    $_nft_forward = @(EOT)
      iifname "wt0" accept comment "netbird mesh -> local"
      oifname "wt0" accept comment "local -> netbird mesh"
      | EOT

    # fw4 doesn't always ship the per-chain include directories
    if $enable and $lan_masquerade {
      file { ['/usr/share/nftables.d/chain-pre', '/usr/share/nftables.d/chain-pre/forward']:
        ensure => directory,
        owner  => 'root',
        group  => 'root',
        mode   => '0755',
        noop   => $noop_value,
      }
    }

    file { '/usr/share/nftables.d/chain-pre/forward/20-netbird.nft':
      ensure  => ensure_file($enable and $lan_masquerade),
      owner   => 'root',
      group   => 'root',
      mode    => '0644',
      content => $_nft_forward,
      noop    => $noop_value,
      notify  => Service['firewall'],
    }

    # A reload swaps the ruleset in place, the default restart flushes it first
    service { 'firewall':
      restart => '/etc/init.d/firewall reload',
      noop    => $noop_value,
    }
  }
}
