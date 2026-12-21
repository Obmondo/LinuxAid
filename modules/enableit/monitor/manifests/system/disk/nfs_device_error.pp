# @summary Class for alerting on unreachable or hung NFS mounts
#
# @param enable Whether to alert when an NFS mount is unreachable or hung. Defaults to true.
#
# @param disable Optional disable parameter for the monitor. Defaults to undef.
#
# @groups monitor_settings enable, disable
#
class monitor::system::disk::nfs_device_error (
  Boolean          $enable  = true,
  Monitor::Disable $disable = undef,
) {
  @@monitor::alert { 'monitor::system::disk::nfs_device_error':
    enable  => $enable,
    disable => $disable,
    tag     => $::trusted['certname'],
  }
}
