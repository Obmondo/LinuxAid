# @summary Class for alerting when a filesystem mount disappears
#
# @param enable Whether to alert when a previously present mount is no longer mounted. Defaults to true.
#
# @param disable Optional disable parameter for the monitor. Defaults to undef.
#
# @groups monitor_settings enable, disable
#
class monitor::system::disk::mount (
  Boolean          $enable  = true,
  Monitor::Disable $disable = undef,
) {
  @@monitor::alert { 'monitor::system::disk::mount':
    enable  => $enable,
    disable => $disable,
    tag     => $::trusted['certname'],
  }
}
