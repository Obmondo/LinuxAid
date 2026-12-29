# @summary Class for managing the Mattermost desktop app
#
# @param manage Boolean to manage the Mattermost desktop app. Debian and Ubuntu only. Defaults to false.
#
# @param enable Boolean to install the Mattermost desktop app, or to remove it when false. Defaults to true.
#
# @param noop_value Optional boolean for noop mode. Defaults to undef.
#
# @groups management manage, enable.
#
# @groups mode noop_value.
#
class common::software::mattermost (
  Boolean               $manage     = false,
  Boolean               $enable     = true,
  Eit_types::Noop_Value $noop_value = undef,
) {
  if $manage {
    contain profile::software::mattermost
  }
}
