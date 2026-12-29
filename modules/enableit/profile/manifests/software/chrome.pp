# Google Chrome, from Google's repository
class profile::software::chrome (
  Boolean               $enable     = $common::software::chrome::enable,
  Eit_types::Noop_Value $noop_value = $common::software::chrome::noop_value,
) {

  $_os_family = $facts['os']['family']

  confine(!($_os_family in ['Debian', 'RedHat']), "Google Chrome is not supported on ${_os_family}")

  if $_os_family == 'Debian' {
    # Reaches the file inside apt::keyring, which noop on it doesn't
    File {
      noop => $noop_value,
    }

    include apt

    $_keyring = '/etc/apt/keyrings/google-chrome.asc'
    $_arch = $facts['os']['architecture'] ? {
      /^(aarch64|arm64)$/ => 'arm64',
      default             => 'amd64',
    }

    apt::keyring { 'google-chrome.asc':
      ensure => ensure_present($enable),
      source => 'https://dl.google.com/linux/linux_signing_key.pub',
      noop   => $noop_value,
    }

    # Chrome's package writes its own repository and key to this file on every install and upgrade.
    # So create the file only when it is missing, for the first install, and leave it to the
    # package after that.
    file { '/etc/apt/sources.list.d/google-chrome.sources':
      ensure  => ensure_file($enable),
      replace => false,
      owner   => 'root',
      group   => 'root',
      mode    => '0644',
      content => @("EOT"),
        # Written by LinuxAid for the first install. Chrome's package replaces it with its own.
        Types: deb
        URIs: https://dl.google.com/linux/chrome-stable/deb/
        Suites: stable
        Components: main
        Architectures: ${_arch}
        Signed-By: ${_keyring}
        | EOT
      require => Apt::Keyring['google-chrome.asc'],
      notify  => Class['apt::update'],
    }

    # unattended-upgrades only installs updates from the origins it is told about
    file { '/etc/apt/apt.conf.d/51linuxaid-google-chrome':
      ensure  => ensure_file($enable),
      owner   => 'root',
      group   => 'root',
      mode    => '0644',
      content => @(EOT),
        // THIS FILE IS MANAGED BY LINUXAID. CHANGES WILL BE LOST.
        // Let unattended-upgrades install Chrome's updates too.
        Unattended-Upgrade::Origins-Pattern {
          "origin=Google LLC";
        };
        | EOT
    }

    # The package can only be found after an apt update, also when this is applied in a noop run
    if $noop_value =~ Boolean {
      Exec <| title == 'apt_update' |> {
        noop => $noop_value,
      }
    }

    package { 'google-chrome-stable':
      ensure  => ensure_present($enable),
      noop    => $noop_value,
      require => [File['/etc/apt/sources.list.d/google-chrome.sources'], Class['apt::update']],
    }
  } else {
    # Chrome's package writes the same repository to this file. dnf-automatic installs its updates.
    yumrepo { 'google-chrome':
      ensure   => ensure_present($enable),
      descr    => 'google-chrome',
      baseurl  => "https://dl.google.com/linux/chrome/rpm/stable/${facts['os']['architecture']}",
      enabled  => 1,
      gpgcheck => 1,
      gpgkey   => 'https://dl.google.com/linux/linux_signing_key.pub',
      noop     => $noop_value,
    }

    package { 'google-chrome-stable':
      ensure  => ensure_present($enable),
      noop    => $noop_value,
      require => Yumrepo['google-chrome'],
    }
  }
}
