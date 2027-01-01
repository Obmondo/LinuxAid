# Vscode
class profile::software::vscode (
  Boolean               $enable     = $common::software::vscode::enable,
  Eit_types::Noop_Value $noop_value = $common::software::vscode::noop_value,
){

  if $facts[os][family] == 'RedHat' {
    yumrepo { 'vscode':
      ensure        => ensure_present($enable),
      noop          => $noop_value,
      baseurl       => 'https://packages.microsoft.com/yumrepos/vscode',
      enabled       => 1,
      gpgcheck      => 1,
      repo_gpgcheck => 1,
      gpgkey        => 'https://packages.microsoft.com/keys/microsoft.asc',
      descr         => 'Visual Studio Code',
    }

    package { 'code':
      ensure => ensure_present($enable),
      noop   => $noop_value,
    }
  }

  if $facts['os']['family'] == 'Debian' {
    include common::system::repo

    # Reaches the files inside apt::keyring and apt::source, which noop on those doesn't
    File {
      noop => $noop_value,
    }

    $_keyring = '/etc/apt/keyrings/microsoft-vscode.asc'

    apt::keyring { 'microsoft-vscode.asc':
      ensure => ensure_present($enable),
      source => 'https://packages.microsoft.com/keys/microsoft.asc',
      noop   => $noop_value,
    }

    # The code package writes this same vscode.sources when there is no source for the repo yet.
    # Use its file name: apt fails if two files give the repo a different key.
    apt::source { 'vscode':
      ensure        => ensure_present($enable),
      source_format => 'sources',
      comment       => 'Visual Studio Code',
      location      => ['https://packages.microsoft.com/repos/code'],
      release       => ['stable'],
      repos         => ['main'],
      architecture  => [$facts['os']['architecture'] ? {
        /^(aarch64|arm64)$/ => 'arm64',
        default             => 'amd64',
      }],
      keyring       => $_keyring,
      noop          => $noop_value,
      require       => Apt::Keyring['microsoft-vscode.asc'],
    }

    # Older versions of the package wrote a .list file instead
    file { '/etc/apt/sources.list.d/vscode.list':
      ensure => absent,
      noop   => $noop_value,
      notify => Class['apt::update'],
    }

    # The package can only be found after an apt update, also when this is applied in a noop run
    if $noop_value =~ Boolean {
      Exec <| title == 'apt_update' |> {
        noop => $noop_value,
      }
    }

    package { 'code':
      ensure  => ensure_present($enable),
      noop    => $noop_value,
      require => Class['apt::update'],
    }
  }
}
