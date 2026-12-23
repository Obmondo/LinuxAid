# SLURM Setup
# slurm installation is done by package,
# which is build by enableit and its in our custom repo
# To generate munge key:
# "dd if=/dev/urandom bs=1 count=1024 > ${key_filename}",
# OR "create-munge-key",
#
class profile::computing::slurm (
  Boolean                        $enable                  = $::role::computing::slurm::enable,
  Eit_types::Noop_Value          $noop_value              = $::role::computing::slurm::noop_value,
  Eit_types::SimpleString        $interface               = $::role::computing::slurm::interface,
  Array[Eit_types::IPCIDR]       $node_cidrs              = $::role::computing::slurm::node_cidrs,
  Eit_types::Version             $slurm_version           = $::role::computing::slurm::slurm_version,
  Eit_types::Version             $munge_version           = $::role::computing::slurm::munge_version,
  Optional[Variant[
    Eit_Files::Source,
    String
  ]]                             $munge_key               = $::role::computing::slurm::munge_key,
  Optional[Eit_Files::Source]    $jwt_key                 = $::role::computing::slurm::jwt_key,
  Boolean                        $slurmctld               = $::role::computing::slurm::slurmctld,
  Boolean                        $slurmdbd                = $::role::computing::slurm::slurmdbd,
  Boolean                        $slurmd                  = $::role::computing::slurm::slurmd,
  Hash                           $nodes                   = $::role::computing::slurm::nodes,
  Hash                           $partitions              = $::role::computing::slurm::partitions,
  String                         $srun_port_range         = $::role::computing::slurm::srun_port_range,
  Stdlib::Port                   $slurmctldport           = $::role::computing::slurm::slurmctld::port,
  Eit_types::Slurm::Metrics       $metrics                 = $::role::computing::slurm::slurmctld::metrics,
  Stdlib::Host                   $accounting_storage_host = $::role::computing::slurm::accounting_storage_host,
  Stdlib::Host                   $control_machine         = $::role::computing::slurm::control_machine,
  # Make DOWN nodes available automatically, even after unexpected reboots. This
  # might not be a good idea, but let's try it for now. The alternative is that
  # we manually have to bring up DOWN nodes.
  Integer[0,2]                   $return_to_service       = $::role::computing::slurm::return_to_service,
  Boolean                        $disable_root_jobs       = $::role::computing::slurm::disable_root_jobs,
  Boolean                        $use_pam                 = $::role::computing::slurm::use_pam,
  Boolean                        $hwloc_enabled           = $::role::computing::slurm::hwloc_enabled,
  String                         $db_buffer_pool_size     = $::role::computing::slurm::slurmdbd::buffer_pool_size,
  String                         $db_log_file_size        = $::role::computing::slurm::slurmdbd::log_file_size,
) {

  # We manually install SLURM and munge packages because we're using packages
  # that we've compiled ourselves. This gets a bit ugly, but it mostly works...
  #
  # NOTE: There's an issue with uninstalling due to the upstream SLURM module
  # being weird.
  if $enable {
    package::install('slurm', {
      ensure => if $enable {
        $slurm_version
      },
    })
  }

  # Don't encrypt if file is supplied
  $_munge_key = type($munge_key) ? {
    String  => { munge_key_content => $munge_key.node_encrypt::secret },
    default => { munge_key_source => eit_files::to_file($munge_key)['resource']['source'] },
  }

  # Determine whether jwt_key should be managed
  $_jwt_key = $jwt_key ? {
    undef   => false,
    default => true,
  }

  # Publish the running slurm version (controller and every worker) as a
  # node_exporter textfile metric, so a Prometheus rule can detect version skew
  # between the controller and the workers. `cluster` groups all nodes that
  # share the same control machine.
  $_running_version = $facts['slurm_running_version']
  if $enable and $_running_version {
    $_textfile_dir = lookup('common::monitor::exporter::node::textfile_directory', Stdlib::AbsolutePath)
    file { "${_textfile_dir}/slurm_version.prom":
      ensure  => file,
      owner   => 'node_exporter',
      group   => 'node_exporter',
      mode    => '0644',
      content => @("EOT"),
        # THIS FILE IS MANAGED BY OBMONDO. CHANGES WILL BE LOST.
        # HELP slurm_node_version_info Running slurm version on this node (value always 1; use the version label).
        # TYPE slurm_node_version_info gauge
        slurm_node_version_info{version="${_running_version}",cluster="${control_machine}"} 1
        | EOT
    }
  }

  if versioncmp($slurm_version, '24.0.11') >= 0 {
    $selecttype_value = 'cons_tres'
  } else {
    $selecttype_value = 'cons_res'
  }

  class { '::slurm':
    ensure                    => ensure_present($enable),
    version                   => $slurm_version,
    # managed by individual ::profile classes
    with_slurmd               => false,
    with_slurmctld            => false,
    with_slurmdbd             => false,
    service_manage            => true,
    authtype                  => 'munge',

    uid                       => 64030,
    gid                       => 64030,

    # Firewall
    manage_firewall           => false,
    # Install/Build
    do_build                  => false,
    do_package_install        => false,
    # PAM
    manage_pam                => $use_pam,
    use_pam                   => $use_pam,
    # Nodes
    nodes                     => $nodes,
    partitions                => $partitions,
    # Accounting
    manage_accounting         => true,
    accountingstoragehost     => $accounting_storage_host,
    # Control
    slurmctldhost             => $control_machine,
    slurmctldport             => $slurmctldport,
    selecttype                => $selecttype_value,
    # Munge
    manage_munge              => true,
    munge_create_key          => false,
    munge_uid                 => 64031,
    munge_gid                 => 64031,

    #JWT
    authalttypes              => if $_jwt_key {[ 'auth/jwt' ]},
    authaltparameters         => if $_jwt_key {[ 'jwt_key=/var/spool/slurm/jwt_hs256.key' ]},

    # Disable the Lua job submit plugin; broken/unnecessary
    jobsubmitplugins          => [],
    returntoservice           => $return_to_service,
    accountingstorageenforce  => [],
    disablerootjobs           => $disable_root_jobs,
    cgroup_taskaffinity       => $hwloc_enabled,
    cgroup_constrainkmemspace => false,
    cgroup_constrainramspace  => false,
    cgroup_constrainswapspace => false,

    *                         => $_munge_key,
  }

  # The daemon services come from the upstream slurm module, which has no
  # noop parameter. Apply noop_value to them, so nodes that otherwise run in
  # noop mode can still have the daemons enforced running and enabled. Without
  # this, a service started by hand but never enabled (package presets are
  # disabled on RHEL) stays down after the next reboot.
  #
  # NOTE: only these Service resources. Do not apply noop_value to files, packages
  # or resource defaults in this class: it exists so services can be enforced while
  # the slurm config stays in noop. Changes to noop'd config files only send noop
  # events, so they do not restart these services either.
  Service <| title == 'munge' or title == 'slurmd' or title == 'slurmctld' or title == 'slurmdbd' |> {
    noop => $noop_value,
  }

  if $enable and $slurmctld {
    package::install ('slurm-slurmctld', {
      ensure => $slurm_version,
    })

    class { '::profile::computing::slurm::slurmctld':
      interface     => $interface ,
      node_cidrs    => $node_cidrs,
      metrics       => $metrics,
      slurm_version => $slurm_version,
      slurmctldport => $slurmctldport,
    }
  }

  if $enable and $slurmdbd {
    package::install ('slurm-slurmdbd', {
      ensure => $slurm_version,
    })

    class { '::profile::computing::slurm::slurmdbd':
      interface           => $interface,
      node_cidrs          => $node_cidrs,
      db_buffer_pool_size => $db_buffer_pool_size,
      db_log_file_size    => $db_log_file_size,
    }
  }

  if $enable and $slurmd {
    package::install ('slurm-slurmd', {
      ensure => $slurm_version,
    })

    class { '::profile::computing::slurm::slurmd':
      interface  => $interface,
      node_cidrs => $node_cidrs,
    }
  }

  if $enable {
    $_slurm_locked_packages = ['slurm'] + [
      if $slurmctld { 'slurm-slurmctld' },
      if $slurmdbd  { 'slurm-slurmdbd' },
      if $slurmd    { 'slurm-slurmd' },
    ].filter |$p| { $p =~ NotUndef }

    $_slurm_locked_packages.each |$pkg| {
      case $facts['package_provider'] {
        'apt': {
          apt::pin { "pin_slurm_${pkg}":
            version  => $slurm_version,
            priority => 999,
            packages => $pkg,
          }
        }
        /^(yum|dnf)$/: {
          $_verparts = split($slurm_version, '-')
          $_ver = $_verparts[0]
          yum::versionlock { $pkg:
            ensure  => present,
            version => $_ver,
            release => $_verparts[1] ? { undef => '*', default => $_verparts[1] },
            arch    => $facts['os']['architecture'],
          }
        }
        default: {
          info("Unsupported package_provider '${facts['package_provider']}' for slurm version locking")
        }
      }
    }
  }

  if !$enable {
    package::remove( ['slurm', 'slurm-slurmdbd', 'slurm-slurmctld', 'slurm-slurmd', 'munge'])
  }
}
