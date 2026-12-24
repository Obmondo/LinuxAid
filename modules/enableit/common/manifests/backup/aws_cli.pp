# @summary Installs aws-cli for obmondo-offsite-upload on servers without docker
#
# The official bundle brings its own python and runs on anything with glibc
# 2.17 or newer. It is linked as obmondo-aws, so it does not get in the way of
# an aws-cli that is already on the server.
#
# @param version The aws-cli version.
#
# @param checksums The sha256 of the bundle for each architecture.
#
# @groups package version, checksums
#
class common::backup::aws_cli (
  String[1]                                   $version   = '2.27.50',
  Hash[Enum['x86_64', 'aarch64'], String[64]] $checksums = {
    'x86_64'  => '2ed5b5a1d92f3aa860034b0d9ec0902574852c3e60916e221414abb6f1504d9e',
    'aarch64' => 'bd8c0bf5e1df241d3a8a3fe3ac40bf0573236735fc6b5e6c86701b8a8c218eff',
  },
) {
  $_arch = $facts['os']['architecture'] ? {
    /^(aarch64|arm64)$/ => 'aarch64',
    default             => 'x86_64',
  }
  $_dir = "/opt/obmondo/aws-cli/${version}"

  stdlib::ensure_packages(['unzip'])

  file { ['/opt/obmondo/aws-cli', $_dir]:
    ensure => directory,
    owner  => 'root',
    group  => 'root',
    mode   => '0755',
  }

  archive { 'obmondo-aws-cli':
    ensure        => present,
    source        => "https://awscli.amazonaws.com/awscli-exe-linux-${_arch}-${version}.zip",
    path          => "${_dir}/awscli.zip",
    extract       => true,
    extract_path  => $_dir,
    creates       => "${_dir}/aws/dist/aws",
    checksum      => $checksums[$_arch],
    checksum_type => 'sha256',
    cleanup       => true,
    require       => [Package['unzip'], File[$_dir]],
  }

  file { '/opt/obmondo/bin/obmondo-aws':
    ensure  => link,
    target  => "${_dir}/aws/dist/aws",
    require => Archive['obmondo-aws-cli'],
  }
}
