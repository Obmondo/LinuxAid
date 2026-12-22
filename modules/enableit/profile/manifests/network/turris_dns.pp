# @summary Keep DNS working on TurrisOS routers without Puppet (see common::network::turris_dns)
class profile::network::turris_dns (
  Boolean               $enable     = $common::network::turris_dns::enable,
  String[1]             $forwarder  = $common::network::turris_dns::forwarder,
  Boolean               $dnssec     = $common::network::turris_dns::dnssec,
  Eit_types::Noop_Value $noop_value = $common::network::turris_dns::noop_value,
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
