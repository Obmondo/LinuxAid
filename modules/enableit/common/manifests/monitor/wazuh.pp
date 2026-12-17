# @summary Class for installing the Wazuh agent and enrolling it with a Wazuh manager
#
# Wazuh then tracks the server's CIS checks, known CVEs, changed files and
# security logs. The enrollment token holds the manager's address and CA
# fingerprint, so a server needs no other setting. Servers without systemd are
# skipped.
#
# @param enable Whether to install and run the Wazuh agent. Defaults to false.
#
# @param enrollment_token Enrollment token from the Wazuh manager, encrypted
#   with eyaml. One token can enrol many servers until it expires. Required when
#   enable is true.
#
# @param version Version of wazuh-agent to install and pin. Keep it at or below
#   the manager's version: Wazuh doesn't support an agent newer than its manager.
#
# @param noop_value Noop value for the Wazuh resources. Defaults to $common::monitor::noop_value.
#
# @param encrypt_params The list of params, which needs to be encrypted
#
# @example Turn it on in hiera
#   common::monitor::wazuh::enable: true
#   common::monitor::wazuh::enrollment_token: ENC[PKCS7,...]
#
# @groups settings enable, version, noop_value
#
# @groups credentials enrollment_token, encrypt_params
#
# @encrypt_params enrollment_token
#
class common::monitor::wazuh (
  Boolean                      $enable           = false,
  Optional[String[1]]          $enrollment_token = undef,
  Pattern[/\A\d+\.\d+\.\d+\z/] $version          = '5.0.0',
  Eit_types::Noop_Value        $noop_value       = $common::monitor::noop_value,
  Eit_types::Encrypt::Params   $encrypt_params   = ['enrollment_token'],
) {
  confine($enable, !$enrollment_token, '`common::monitor::wazuh::enrollment_token` must be set to enable the Wazuh agent')

  if $enable and $facts['init_system'] == 'systemd' {
    # apt also needs the package revision. yum, dnf and zypper match without it.
    $_package_version = $facts['package_provider'] ? {
      'apt'   => "${version}-1",
      default => $version,
    }

    package { 'wazuh-agent':
      ensure => $_package_version,
      noop   => $noop_value,
    }

    # Pinned, so patching can't move the agent past its manager.
    case $facts['package_provider'] {
      'apt': {
        apt::pin { 'pin wazuh-agent':
          version  => $_package_version,
          priority => 999,
          packages => 'wazuh-agent',
        }

        File <| title == '/etc/apt/preferences.d/pin_wazuh-agent.pref' |> {
          noop => $noop_value,
        }
      }
      /^(yum|dnf)$/: {
        # A lock on the old version would block the upgrade to a new one.
        yum::versionlock { 'wazuh-agent':
          version => $version,
          before  => Package['wazuh-agent'],
        }
      }
      'zypper': {
        zypprepo::versionlock { "wazuh-agent-${version}-*.${facts['os']['architecture']}": }
      }
      default: {}
    }

    $_token_file = '/etc/obmondo/wazuh_enrollment_token'

    # The token can enrol more agents, so it is removed once this one has its key.
    if $facts['wazuh_agent_enrolled'] {
      file { $_token_file:
        ensure => absent,
        noop   => $noop_value,
      }
    } else {
      # Without a name here, the agent enrols under its host name.
      file_line { 'wazuh-agent certname':
        path    => '/var/ossec/etc/ossec.conf',
        line    => "    <enrollment><agent_name>${trusted['certname']}</agent_name></enrollment>",
        match   => '^\s*<enrollment><agent_name>',
        after   => '^\s*<agent>\s*$',
        noop    => $noop_value,
        require => Package['wazuh-agent'],
      }

      # strip drops the newline that `echo <token> | bin/eyaml.sh` encrypts too.
      file { $_token_file:
        ensure  => file,
        owner   => 'root',
        group   => 'root',
        mode    => '0600',
        content => $enrollment_token.strip.node_encrypt::secret,
        noop    => $noop_value,
      }

      exec { 'wazuh-agent-auth':
        command => "/var/ossec/bin/wazuh-agent-auth --token-file ${_token_file}",
        unless  => 'test -s /var/ossec/etc/client.keys',
        path    => '/usr/bin:/bin',
        noop    => $noop_value,
        require => [
          File[$_token_file],
          File_line['wazuh-agent certname'],
        ],
        notify  => Service['wazuh-agent'],
      }
    }

    service { 'wazuh-agent':
      ensure  => running,
      enable  => true,
      noop    => $noop_value,
      require => Package['wazuh-agent'],
    }
  }
}
