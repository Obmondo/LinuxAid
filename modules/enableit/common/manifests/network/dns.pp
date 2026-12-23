# @summary Class for keeping the DNS forwarding of a router working
#
# Installs a script that cron runs every 5 minutes. It restores the DNS forwarding settings when
# they change, and restarts the resolver when lookups fail while the uplink works. It runs locally
# because Puppet and NetBird both need DNS. DNS settings changed by hand are reverted.
#
# The defaults are in Hiera, per OS. Only TurrisOS is supported. This is separate from
# common::system::dns, which pulls in common::system and so needs full host management.
#
# @param enable Boolean to enable or disable the DNS repair.
#
# @param forwarder
#   The DNS forwarder to use. On TurrisOS, a file name in /etc/resolver/dns_servers, without `.conf`.
#
# @param dnssec Boolean to enable or disable DNSSEC validation.
#
# @param noop_value Optional boolean to enable no-operation mode.
#
# @groups settings enable, forwarder, dnssec.
#
# @groups operations noop_value.
#
class common::network::dns (
  Boolean                        $enable,
  Pattern[/\A[A-Za-z0-9_.-]+\z/] $forwarder,
  Boolean                        $dnssec,
  Eit_types::Noop_Value          $noop_value = undef,
) {
  confine($enable, $facts['os']['name'] != 'TurrisOS',
  '`common::network::dns` only supports TurrisOS')

  include profile::network::dns
}
