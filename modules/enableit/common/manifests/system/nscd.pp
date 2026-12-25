# @summary Class for managing NSCD setup, caching DNS daemon, locally on client
#
# @param manage Whether to install and run nscd. Defaults to true.
#
# @groups management manage
#
class common::system::nscd (
  Boolean $manage = true,
) {
  if $manage {
    contain profile::system::nscd
  }
}
