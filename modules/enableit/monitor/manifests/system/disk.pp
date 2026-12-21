# @summary Class for managing disk monitoring
#
class monitor::system::disk {
  contain monitor::system::disk::usage
  contain monitor::system::disk::fillingup
  contain monitor::system::disk::mount
  contain monitor::system::disk::mountpoint_readonly
  contain monitor::system::disk::nfs_device_error
}
