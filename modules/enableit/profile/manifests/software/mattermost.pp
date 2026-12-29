# Mattermost desktop app, from Mattermost's repository
class profile::software::mattermost (
  Boolean               $enable     = $common::software::mattermost::enable,
  Eit_types::Noop_Value $noop_value = $common::software::mattermost::noop_value,
) {

  $_os_family = $facts['os']['family']

  # Mattermost has a package repository only for Debian and Ubuntu. For other systems it publishes
  # single packages, which would never get updates.
  confine($_os_family != 'Debian', "The Mattermost desktop app is only supported on Debian and Ubuntu, not on ${_os_family}")

  # Reaches the files inside apt::keyring and apt::source, which noop on those doesn't
  File {
    noop => $noop_value,
  }

  $_keyring = '/etc/apt/keyrings/mattermost.asc'

  apt::keyring { 'mattermost.asc':
    ensure => ensure_present($enable),
    source => 'https://deb.packages.mattermost.com/pubkey.gpg',
    noop   => $noop_value,
  }

  # Mattermost's setup script writes the repository to this file. Use its name, so a repository
  # that was added by hand is replaced, not listed twice with a different key.
  apt::source { 'mattermost_stable':
    ensure   => ensure_present($enable),
    comment  => 'Mattermost',
    location => 'https://deb.packages.mattermost.com',
    release  => 'stable',
    repos    => 'main',
    keyring  => $_keyring,
    noop     => $noop_value,
    require  => Apt::Keyring['mattermost.asc'],
  }

  # unattended-upgrades only installs updates from the origins it is told about
  file { '/etc/apt/apt.conf.d/51linuxaid-mattermost':
    ensure  => ensure_file($enable),
    owner   => 'root',
    group   => 'root',
    mode    => '0644',
    content => @(EOT),
      // THIS FILE IS MANAGED BY LINUXAID. CHANGES WILL BE LOST.
      // Let unattended-upgrades install Mattermost's updates too.
      Unattended-Upgrade::Origins-Pattern {
        "origin=Mattermost";
      };
      | EOT
  }

  # The package can only be found after an apt update, also when this is applied in a noop run
  if $noop_value =~ Boolean {
    Exec <| title == 'apt_update' |> {
      noop => $noop_value,
    }
  }

  package { 'mattermost-desktop':
    ensure  => ensure_present($enable),
    noop    => $noop_value,
    require => Class['apt::update'],
  }
}
