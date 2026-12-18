# @summary Class for installing the Wazuh agent and enrolling it with a Wazuh manager
#
# Wazuh then tracks the server's CIS checks, known CVEs, changed files and
# security logs. Servers without systemd are skipped.
#
# @param enable Whether to install and run the Wazuh agent. Defaults to false.
#
# @param manager Address of the Wazuh manager, the same one the enrollment token
#   was created for. Required when enable is true.
#
# @param enrollment_token Enrollment token from the Wazuh manager, encrypted
#   with eyaml. One token can enrol many servers until it expires. Required when
#   enable is true.
#
# @param groups Wazuh agent groups the agent enrols into, for example the
#   customer and the kind of server. Each group must already exist on the
#   manager, or the enrolment is refused. Only used when the agent enrols: to
#   move an enrolled agent, change its groups in the Wazuh dashboard or API.
#   Defaults to no group, which puts the agent in the manager's default group.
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
#   common::monitor::wazuh::manager: wazuh.example.com
#   common::monitor::wazuh::enrollment_token: ENC[PKCS7,...]
#   common::monitor::wazuh::groups: ['acme', 'webservers']
#
# @groups settings enable, manager, groups, version, noop_value
#
# @groups credentials enrollment_token, encrypt_params
#
# @encrypt_params enrollment_token
#
class common::monitor::wazuh (
  Boolean                      $enable           = false,
  Optional[Stdlib::Host]       $manager          = undef,
  Optional[String[1]]          $enrollment_token = undef,
  # Wazuh's own rule for group names: not ".", ".." or "all".
  Array[Pattern[/\A(?!(\.{1,2}|all)\z)[A-Za-z0-9._-]+\z/]] $groups = [],
  Pattern[/\A\d+\.\d+\.\d+\z/] $version          = '5.0.0',
  Eit_types::Noop_Value        $noop_value       = $common::monitor::noop_value,
  Eit_types::Encrypt::Params   $encrypt_params   = ['enrollment_token'],
) {
  confine($enable, !($manager and $enrollment_token), '`common::monitor::wazuh::manager` and `common::monitor::wazuh::enrollment_token` must be set to enable the Wazuh agent')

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

    # Follows Wazuh's default config, with active response turned off. Enrolling
    # rewrites the manager here if the token was created for another address.
    file { '/var/ossec/etc/ossec.conf':
      ensure  => file,
      owner   => 'root',
      group   => 'wazuh',
      mode    => '0640',
      content => epp('common/monitor/wazuh/ossec.conf.epp', {
          manager    => $manager,
          agent_name => $trusted['certname'],
          groups     => $groups.unique,
          os_family  => $facts['os']['family'],
      }),
      noop    => $noop_value,
      require => Package['wazuh-agent'],
      notify  => Service['wazuh-agent'],
    }

    $_token_file = '/etc/obmondo/wazuh_enrollment_token'

    # An enrolled agent has its own key and needs no token.
    unless $facts['wazuh_agent_enrolled'] {
      # strip drops the newline that `echo <token> | bin/eyaml.sh` encrypts too.
      file { $_token_file:
        ensure  => file,
        owner   => 'root',
        group   => 'root',
        mode    => '0600',
        content => $enrollment_token.strip.node_encrypt::secret,
        noop    => $noop_value,
        before  => Service['wazuh-agent'],
      }
    }

    file { '/etc/systemd/system/wazuh-agent.service.d':
      ensure => directory,
      owner  => 'root',
      group  => 'root',
      mode   => '0755',
      noop   => $noop_value,
    }

    # Enrols the agent when it starts without a key, then empties the token file,
    # because the token can enrol more agents. The commands only get the path of
    # the file, so the token never shows in the process list.
    $_enroll_override = @("EOT")
      # THIS FILE IS MANAGED BY OBMONDO. CHANGES WILL BE LOST.
      [Service]
      ExecStartPre=/bin/sh -c 'test -s /var/ossec/etc/client.keys || /var/ossec/bin/wazuh-agent-auth --token-file ${_token_file}'
      ExecStartPost=/usr/bin/truncate --no-create --size=0 ${_token_file}
      | EOT

    file { '/etc/systemd/system/wazuh-agent.service.d/enroll.conf':
      ensure  => file,
      owner   => 'root',
      group   => 'root',
      mode    => '0644',
      content => $_enroll_override,
      noop    => $noop_value,
      before  => Service['wazuh-agent'],
    }

    service { 'wazuh-agent':
      ensure  => running,
      enable  => true,
      noop    => $noop_value,
      require => Package['wazuh-agent'],
    }
  }
}
