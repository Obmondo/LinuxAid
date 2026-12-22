#!/bin/sh
# THIS FILE IS MANAGED BY OBMONDO. CHANGES WILL BE LOST.
#
# Keeps DNS working on a TurrisOS router without Puppet, which needs DNS itself.
# Usage: turris-dns-repair <forwarder> <ignore_root_key: 0|1>

PATH=/usr/sbin:/usr/bin:/sbin:/bin
export PATH

forwarder="$1"
ignore_root_key="$2"

log() {
  logger -t turris-dns-repair "$1"
}

if [ -z "$forwarder" ] || [ -z "$ignore_root_key" ]; then
  echo "Usage: $0 <forwarder> <ignore_root_key: 0|1>" >&2
  exit 2
fi

# TurrisOS silently ignores a forwarder without a definition file
if [ ! -f "/etc/resolver/dns_servers/${forwarder}.conf" ]; then
  log "forwarder ${forwarder} is not in /etc/resolver/dns_servers, leaving DNS alone"
  exit 1
fi

changed=''

ensure_option() {
  current=$(uci -q get "resolver.common.$1")
  [ "$current" = "$2" ] && return 0

  if ! uci set "resolver.common.$1=$2"; then
    log "could not set resolver.common.$1"
    exit 1
  fi
  changed="${changed} $1:'${current}'->'$2'"
}

ensure_option forward_upstream 1
ensure_option forward_custom "$forwarder"
ensure_option ignore_root_key "$ignore_root_key"

if [ -n "$changed" ]; then
  if ! uci commit resolver; then
    log 'could not commit the resolver settings'
    exit 1
  fi
  log "settings had changed, restarting the resolver:${changed}"
  /etc/init.d/resolver restart
  exit
fi

# nslookup's exit code differs between builds, but only an answer prints "Name:"
resolves() {
  nslookup "$1" 127.0.0.1 2>/dev/null | grep -q '^Name:'
}

if resolves cloudflare.com || resolves turris.cz; then
  exit 0
fi

# Without an uplink the resolver is not the problem
ping -c 1 -W 3 1.1.1.1 >/dev/null 2>&1 || exit 0

log 'lookups fail while 1.1.1.1 is reachable, restarting the resolver'
/etc/init.d/resolver restart
