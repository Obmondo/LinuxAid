# ClusterAid, and the tools to work on KubeAid, ClusterAid and LinuxAid
class profile::workstation::obmondo_tools (
  Boolean               $auto_updates = $profile::workstation::auto_updates,
  Eit_types::Noop_Value $noop_value   = $profile::workstation::noop_value,
) {

  $_os_family = $facts['os']['family']
  $_arch      = profile::arch()

  # ClusterAid's package and the kubectl and Helm repositories are for Debian and Ubuntu
  confine($_os_family != 'Debian', "Obmondo's tools are only supported on Debian and Ubuntu, not on ${_os_family}")
  confine(!($_arch in ['amd64', 'arm64']), "Obmondo's tools are only supported on amd64 and arm64, not on ${_arch}")

  # The versions to install, with the sha256 checksums of their downloads
  $_clusteraid      = lookup('common::workstation::obmondo_tools::clusteraid', Hash)
  $_kubeseal        = lookup('common::workstation::obmondo_tools::kubeseal', Hash)
  $_go              = lookup('common::workstation::obmondo_tools::go', Hash)
  $_kubectl_version = lookup('common::workstation::obmondo_tools::kubectl_version', String)

  File {
    noop => $noop_value,
  }
  Package {
    noop => $noop_value,
  }
  Archive {
    noop => $noop_value,
  }

  include apt

  # Downloads that are kept are checked against the checksum on every run, so a new version,
  # which has another checksum, is downloaded again
  file { '/var/cache/linuxaid':
    ensure => directory,
    owner  => 'root',
    group  => 'root',
    mode   => '0755',
  }

  ##############
  # ClusterAid #
  ##############

  $_clusteraid_deb = '/var/cache/linuxaid/clusteraid.deb'

  archive { $_clusteraid_deb:
    ensure        => present,
    source        => "https://github.com/Obmondo/clusteraid/releases/download/v${_clusteraid['version']}/clusteraid_v${_clusteraid['version']}_linux_${_arch}.deb",
    checksum      => $_clusteraid['sha256'][$_arch],
    checksum_type => 'sha256',
    require       => File['/var/cache/linuxaid'],
  }

  package { 'clusteraid':
    ensure  => $_clusteraid['version'],
    source  => $_clusteraid_deb,
    require => Archive[$_clusteraid_deb],
  }

  ####################
  # kubectl and Helm #
  ####################

  # Named as in their install guides, so a repository that was added by hand is replaced, not
  # listed twice with another key, which apt refuses
  apt::keyring { 'kubernetes.asc':
    source => "https://pkgs.k8s.io/core:/stable:/${_kubectl_version}/deb/Release.key",
    noop   => $noop_value,
  }

  apt::source { 'kubernetes':
    comment  => 'Kubernetes, for kubectl',
    location => "https://pkgs.k8s.io/core:/stable:/${_kubectl_version}/deb/",
    release  => '/',
    keyring  => '/etc/apt/keyrings/kubernetes.asc',
    noop     => $noop_value,
    require  => Apt::Keyring['kubernetes.asc'],
  }

  apt::keyring { 'helm.asc':
    source => 'https://packages.buildkite.com/helm-linux/helm-debian/gpgkey',
    noop   => $noop_value,
  }

  apt::source { 'helm-stable-debian':
    comment  => 'Helm',
    location => 'https://packages.buildkite.com/helm-linux/helm-debian/any/',
    release  => 'any',
    repos    => 'main',
    keyring  => '/etc/apt/keyrings/helm.asc',
    noop     => $noop_value,
    require  => Apt::Keyring['helm.asc'],
  }

  # The packages can only be found after an apt update, also when this is applied in a noop run
  if $noop_value =~ Boolean {
    Exec <| title == 'apt_update' |> {
      noop => $noop_value,
    }
  }

  # With auto_updates on, they follow their repositories: a new kubectl_version also moves
  # kubectl to that version
  $_repository_tools_ensure = $auto_updates ? {
    true    => 'latest',
    default => 'present',
  }

  package { ['kubectl', 'helm']:
    ensure  => $_repository_tools_ensure,
    require => [Apt::Source['kubernetes', 'helm-stable-debian'], Class['apt::update']],
  }

  ############
  # kubeseal #
  ############

  # Each version gets its own directory, with /usr/local/bin/kubeseal pointing to the current one,
  # so clearing /var/cache/linuxaid does not prevent future upgrades.
  $_kubeseal_root    = '/usr/local/lib/linuxaid-kubeseal'
  $_kubeseal_dir     = "${_kubeseal_root}/${_kubeseal['version']}"
  $_kubeseal_tarball = "/var/cache/linuxaid/kubeseal-${_kubeseal['version']}-linux-${_arch}.tar.gz"

  file { $_kubeseal_root:
    ensure       => directory,
    owner        => 'root',
    group        => 'root',
    mode         => '0755',
    # Deletes the earlier versions
    recurse      => true,
    recurselimit => 1,
    purge        => true,
    force        => true,
    backup       => false,
  }

  file { $_kubeseal_dir:
    ensure => directory,
    owner  => 'root',
    group  => 'root',
    mode   => '0755',
  }

  archive { $_kubeseal_tarball:
    ensure          => present,
    source          => "https://github.com/bitnami/sealed-secrets/releases/download/v${_kubeseal['version']}/kubeseal-${_kubeseal['version']}-linux-${_arch}.tar.gz",
    checksum        => $_kubeseal['sha256'][$_arch],
    checksum_type   => 'sha256',
    extract         => true,
    extract_path    => $_kubeseal_dir,
    # The files in the tarball belong to the user that built it
    extract_command => 'tar xzf %s --no-same-owner kubeseal',
    creates         => "${_kubeseal_dir}/kubeseal",
    cleanup         => true,
    require         => [File['/var/cache/linuxaid'], File[$_kubeseal_dir]],
  }

  file { '/usr/local/bin/kubeseal':
    ensure  => link,
    target  => "${_kubeseal_dir}/kubeseal",
    require => Archive[$_kubeseal_tarball],
  }

  ######
  # Go #
  ######

  # Each version gets its own directory, as unpacking one over another breaks Go. go and gofmt in
  # /usr/local/bin point to the current one. Go's own setting GOTOOLCHAIN=auto downloads a newer
  # Go when a project needs one.
  $_go_root    = '/usr/local/lib/linuxaid-go'
  $_go_dir     = "${_go_root}/${_go['version']}"
  $_go_tarball = "/var/cache/linuxaid/go${_go['version']}.linux-${_arch}.tar.gz"

  file { $_go_root:
    ensure       => directory,
    owner        => 'root',
    group        => 'root',
    mode         => '0755',
    # Deletes the earlier versions
    recurse      => true,
    recurselimit => 1,
    purge        => true,
    force        => true,
    backup       => false,
  }

  file { $_go_dir:
    ensure => directory,
    owner  => 'root',
    group  => 'root',
    mode   => '0755',
  }

  archive { $_go_tarball:
    ensure          => present,
    source          => "https://go.dev/dl/go${_go['version']}.linux-${_arch}.tar.gz",
    checksum        => $_go['sha256'][$_arch],
    checksum_type   => 'sha256',
    extract         => true,
    extract_path    => $_go_dir,
    extract_command => 'tar xzf %s --no-same-owner',
    creates         => "${_go_dir}/go/bin/go",
    cleanup         => true,
    require         => [File['/var/cache/linuxaid'], File[$_go_dir]],
  }

  ['go', 'gofmt'].each |$_command| {
    file { "/usr/local/bin/${_command}":
      ensure  => link,
      target  => "${_go_dir}/go/bin/${_command}",
      require => Archive[$_go_tarball],
    }
  }

  ############
  # LinuxAid #
  ############

  # The checks in LinuxAid's AGENTS.md. Bundler installs a module's gems for its tests, and
  # ruby-dev builds the ones with native code.
  package { ['puppet-lint', 'yamllint', 'ruby-bundler', 'ruby-dev']:
    ensure => present,
  }
}
