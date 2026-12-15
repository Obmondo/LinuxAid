# @summary Class for installing osquery and the query list of the obmondo_osquery fact
#
# The obmondo_osquery fact runs these queries with the osqueryi shell on every
# Puppet run and reports their rows. The osqueryd daemon is not used, so it is
# kept stopped and disabled. osquery is only packaged for the Debian and RedHat
# families; other systems are skipped.
#
# @param enable Whether to install osquery and write the query list. Defaults to true in the common module data.
#
# @param queries Named queries for the obmondo_osquery fact. Each has `sql`, and
#   optionally `timeout` in seconds (default 10, at most 60) and `max_rows`
#   (default 500, at most 5000). Never select cmdline or environment columns,
#   and leave out values that change on every run, like pids, counters and
#   times. Merged by name with the defaults in the common module data; set a
#   name to null to drop a default query. The name `error` is reserved.
#
# @param noop_value Noop value for the osquery resources. Defaults to $common::monitor::noop_value.
#
# @groups settings enable, noop_value
#
# @groups queries queries
#
class common::monitor::osquery (
  Boolean               $enable     = false,
  Hash[
    Pattern[/\A[a-z][a-z0-9_]*\z/],
    Optional[Struct[{
      sql                => String[1],
      Optional[timeout]  => Integer[1, 60],
      Optional[max_rows] => Integer[1, 5000],
    }]]
  ]                     $queries    = {},
  Eit_types::Noop_Value $noop_value = $common::monitor::noop_value,
) {
  if $enable and $facts['os']['family'] in ['Debian', 'RedHat'] {
    $_queries = $queries.filter |$_name, $_query| { $_query =~ NotUndef }

    confine('error' in $_queries, 'The query name "error" is reserved by the obmondo_osquery fact')

    package { 'osquery':
      ensure => installed,
      noop   => $noop_value,
    }

    service { 'osqueryd':
      ensure  => stopped,
      enable  => false,
      noop    => $noop_value,
      require => Package['osquery'],
    }

    # The obmondo_osquery fact reads its queries from this path.
    file { '/etc/obmondo/osquery':
      ensure => directory,
      owner  => 'root',
      group  => 'root',
      mode   => '0755',
      noop   => $noop_value,
    }

    file { '/etc/obmondo/osquery/queries.json':
      ensure  => file,
      owner   => 'root',
      group   => 'root',
      mode    => '0644',
      content => stdlib::to_json_pretty($_queries),
      noop    => $noop_value,
    }
  }
}
