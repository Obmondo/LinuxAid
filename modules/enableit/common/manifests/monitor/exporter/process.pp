# @summary Class for removing the Prometheus process exporter
#
# Delete this class, and its include in common::monitor::exporter, once every server has run it.
#
# @param noop_value Noop value for the removal. Defaults to $common::monitor::exporter::noop_value.
#
# @groups settings noop_value
#
class common::monitor::exporter::process (
  Eit_types::Noop_Value $noop_value = $common::monitor::exporter::noop_value,
) {
  File {
    noop => $noop_value,
  }
  Service {
    noop => $noop_value,
  }
  Package {
    noop => $noop_value,
  }
  User {
    noop => $noop_value,
  }
  Group {
    noop => $noop_value,
  }
  Exec {
    noop => $noop_value,
  }

  # Stops and disables the service, then removes the unit file and reloads systemd
  systemd::unit_file { 'process-exporter.service':
    ensure => absent,
    enable => false,
    active => false,
  }

  # Only dpkg reports purged; yum and dnf would retry the purge every run, and zypper cannot purge
  $_package_ensure = $facts['os']['family'] ? {
    'Debian' => 'purged',
    default  => 'absent',
  }

  package { 'obmondo-process-exporter':
    ensure  => $_package_ensure,
    require => Service['process-exporter.service'],
  }

  file { ['/etc/process-exporter.yaml', "${common::monitor::prometheus::env_file_path}/process-exporter"]:
    ensure => absent,
  }

  user { 'process_exporter':
    ensure  => absent,
    require => Package['obmondo-process-exporter'],
  }

  group { 'process_exporter':
    ensure  => absent,
    require => User['process_exporter'],
  }
}
