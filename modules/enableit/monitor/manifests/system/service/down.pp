# @summary Class for monitoring system services that are down
#
# @param enable Boolean to enable or disable the monitor. Defaults to true.
#
# @param blacklist Array of exact service names to blacklist. Defaults to an empty array.
#   Entries are matched literally, so wildcards do nothing here: use blacklist_regex.
#
# @param blacklist_regex Array of regular expressions (Go RE2 syntax) for unit names
#   to stop monitoring, e.g. 'vsts[.]agent[.].*[.]service'. Each pattern must match the
#   whole unit name, including the '.service' suffix. Backslashes are not allowed:
#   write '[.]' for a literal dot (see Monitor::Unit_regex). Matching units are dropped by the
#   node_exporter systemd collector (--collector.systemd.unit-exclude), so no systemd
#   metrics are collected for them. Defaults to an empty array.
#
# @param disable Optional Monitor::Disable to disable the monitor.
#
# @param override Optional Monitor::Override for overriding threshold conditions.
#
# @groups activation enable, disable.
#
# @groups configuration blacklist, blacklist_regex, override.
#
class monitor::system::service::down (
  Boolean       $enable    = true,
  Array[String] $blacklist = [],
  # NOTE: read by common::monitor::exporter::node, which builds the unit-exclude flag
  Array[Monitor::Unit_regex] $blacklist_regex = [],

  Monitor::Disable  $disable  = undef,
  Monitor::Override $override = undef,
) {
  @@monitor::alert { $name:
    enable  => $enable,
    disable => $disable,
    tag     => $::trusted['certname'],
  }
  $blacklist.each |$_service| {
    # A regex here would be exported as a literal label value and never match.
    # Backslash is allowed: systemd escapes characters in unit names, e.g. '\x2d'.
    if $_service =~ /[*?^$\[\]()|+]/ {
      warning("monitor::system::service::down::blacklist entry '${_service}' looks like a regex and is ignored. Use monitor::system::service::down::blacklist_regex instead.")
      next()
    }
    $_service_name = if $_service.match(/\.service$/) {
      $_service
    } else {
      "${_service}.service"
    }
    @@monitor::threshold { "${name}::blacklist::${_service_name}":
      record   => "${name}::blacklist",
      expr     => 1,
      override => $override,
      tag      => $::trusted['certname'],
      labels   => {
        'name' => $_service_name,
      }
    }
  }
}
