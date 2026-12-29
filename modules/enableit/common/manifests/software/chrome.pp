# @summary Class for managing Google Chrome
#
# @param manage Boolean to manage Google Chrome. Defaults to false.
#
# @param enable Boolean to install Google Chrome, or to remove it when false. Defaults to true.
#
# @param noop_value Optional boolean for noop mode. Defaults to undef.
#
# @groups management manage, enable.
#
# @groups mode noop_value.
#
class common::software::chrome (
  Boolean               $manage     = false,
  Boolean               $enable     = true,
  Eit_types::Noop_Value $noop_value = undef,
) {
  if $manage {
    contain profile::software::chrome
  }
}
