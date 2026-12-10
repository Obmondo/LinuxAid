# @summary Class for monitoring the system update run by linuxaid-cli
#
# @param enable Boolean indicating whether system update monitoring is enabled. Defaults to true.
#
# @groups configuration enable
#
class monitor::system::update (
  Boolean $enable = true,
) {
  @@monitor::alert { "${title}::environment_fetch_failed":
    enable => $enable,
    tag    => $::trusted['certname'],
  }
}
