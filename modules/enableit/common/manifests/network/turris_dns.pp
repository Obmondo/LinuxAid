# @summary Class for keeping DNS working on TurrisOS routers
#
# Installs a script that cron runs every 5 minutes. It restores the DNS forwarding settings when
# they change, and restarts the resolver when lookups fail while the uplink works. It runs locally
# because Puppet and NetBird both need DNS. DNS settings changed in reForis are reverted.
#
# @param enable Boolean to enable or disable the DNS repair. Enabled by default on TurrisOS.
#
# @param forwarder
#   The DNS forwarder to use, as named in /etc/resolver/dns_servers on the router, without `.conf`.
#
# @param dnssec Boolean to enable or disable DNSSEC validation.
#
# @param noop_value Optional boolean to enable no-operation mode.
#
# @groups settings enable, forwarder, dnssec.
#
# @groups operations noop_value.
#
class common::network::turris_dns (
  Boolean                         $enable     = false,
  Pattern[/\A[A-Za-z0-9_.-]+\z/]  $forwarder  = '99_cloudflare',
  Boolean                         $dnssec     = true,
  Eit_types::Noop_Value           $noop_value = undef,
) {
  confine($enable, $facts['os']['name'] != 'TurrisOS',
  '`common::network::turris_dns` only supports TurrisOS')

  include profile::network::turris_dns
}
