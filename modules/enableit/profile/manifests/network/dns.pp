# @summary Keep the DNS forwarding of a router working without Puppet (see common::network::dns)
class profile::network::dns (
  Boolean               $enable     = $common::network::dns::enable,
  String[1]             $forwarder  = $common::network::dns::forwarder,
  Boolean               $dnssec     = $common::network::dns::dnssec,
  Eit_types::Noop_Value $noop_value = $common::network::dns::noop_value,
) {
  $_script = '/usr/sbin/turris-dns-repair'

  # The resolver option is inverted: ignoring the root key turns DNSSEC validation off
  $_ignore_root_key = $dnssec ? {
    true    => 0,
    default => 1,
  }

  file { $_script:
    ensure => ensure_file($enable),
    owner  => 'root',
    group  => 'root',
    mode   => '0755',
    source => 'puppet:///modules/profile/network/turris-dns-repair.sh',
    noop   => $noop_value,
  }

  cron { 'turris-dns-repair':
    ensure  => ensure_present($enable),
    command => "${_script} ${forwarder} ${_ignore_root_key}",
    user    => 'root',
    minute  => '*/5',
    noop    => $noop_value,
    require => File[$_script],
  }
}
