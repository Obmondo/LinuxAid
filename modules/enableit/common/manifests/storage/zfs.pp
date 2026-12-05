# @summary Class for managing ZFS storage and utilities
#
# @param enable Boolean indicating if ZFS should be enabled. Defaults to false.
#
# @param allow_sync_from List of authorized sync sources.
#
# @param pools ZFS storage pool configurations.
#
# @param replications Configurations for data replications.
#
# @param datasets Properties to set on ZFS datasets, keyed by dataset name, as `zfs`
# resource attributes (e.g. `acltype: posix`). Managed even when `enable` is false, so
# hosts whose ZFS is installed outside LinuxAid (e.g. using KubeAid StorageCTL) can use
# it; skipped on hosts without ZFS. Defaults to {}.
#
# @param arc_max Maximum size of the ZFS ARC (read cache) in bytes, so it can't take memory
# the host's workloads need. Written as the zfs_arc_max module option in
# /etc/modprobe.d/zfs.conf and applied to the loaded module right away. Like `datasets`,
# managed even when `enable` is false and skipped on hosts without ZFS. If ZFS is loaded
# from the initramfs (root on ZFS), run update-initramfs for it to survive a reboot.
# Defaults to undef (ZFS default: half of RAM).
#
# @groups general enable
#
# @groups replication allow_sync_from, pools, replications
#
# @groups datasets datasets
#
# @groups tuning arc_max
#
class common::storage::zfs (
  Boolean                       $enable          = false,
  Array[String]                 $allow_sync_from = [],
  Sanoid::Pools                 $pools           = {},
  Sanoid::Syncoid::Replications $replications    = {},
  Hash[String, Hash]            $datasets        = {},
  Optional[Integer[1]]          $arc_max         = undef,
) inherits common::storage {

  if $enable {
    include profile::storage::zfs
  }

  if $facts['zfs_version'] {
    $datasets.each |$_dataset, $_properties| {
      zfs { $_dataset:
        * => $_properties,
      }
    }

    if $arc_max {
      kmod::option { 'zfs_arc_max':
        module => 'zfs',
        option => 'zfs_arc_max',
        value  => $arc_max,
      }

      $_arc_max_param = '/sys/module/zfs/parameters/zfs_arc_max'
      exec { 'zfs_arc_max runtime':
        command => "/bin/sh -c 'echo ${arc_max} > ${_arc_max_param}'",
        onlyif  => "/usr/bin/test -w ${_arc_max_param}",
        unless  => "/bin/grep -qx ${arc_max} ${_arc_max_param}",
      }
    }
  }
}
