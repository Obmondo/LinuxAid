# @summary Class for alerting when / or /home is mounted read-only
#
# @param enable Whether to alert when / or /home is in read-only mode. Defaults to true.
#
# @param disable Optional disable parameter for the monitor. Defaults to undef.
#
# @groups monitor_settings enable, disable
#
class monitor::system::disk::mountpoint_readonly (
  Boolean          $enable  = true,
  Monitor::Disable $disable = undef,
) {
  @@monitor::alert { 'monitor::system::disk::mountpoint::readonly':
    enable  => $enable,
    disable => $disable,
    tag     => $::trusted['certname'],
  }
}
