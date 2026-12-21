# @summary Class for alerting when a filesystem is predicted to fill up
#
# @param enable Whether to alert when a filesystem is predicted to fill up within 2 days. Defaults to true.
#
# @param disable Optional disable parameter for the monitor. Defaults to undef.
#
# @groups monitor_settings enable, disable
#
class monitor::system::disk::fillingup (
  Boolean          $enable  = true,
  Monitor::Disable $disable = undef,
) {
  @@monitor::alert { 'monitor::system::disk::fillingup':
    enable  => $enable,
    disable => $disable,
    tag     => $::trusted['certname'],
  }
}
