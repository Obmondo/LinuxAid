
# @summary Developer laptop or desktop: endpoint security settings plus development tools.
#
# The common module assumes a server; role::workstation::developer's data in common turns off
# what doesn't fit a laptop (sshd, server monitoring, fixed timezone, updates that reboot).
#
# @param lock_after_minutes Lock the GNOME screen after this many idle minutes. Users can't change it. Defaults to 10.
#
# @param auto_updates Install updates in the background, without rebooting. Defaults to true.
#
# @param block_usb Block USB devices, except keyboards, mice, security keys, headsets, webcams, hubs and what is built in. Defaults to false: they are only reported, in the usb_devices fact.
#
# @param allow_usb_devices USB devices to allow as well when block_usb is on, by the ID that lsusb shows, e.g. 0bda:8153. Defaults to none.
#
# @param firewall Block incoming connections from Wi-Fi and wired networks, also to ports that Docker publishes. Defaults to true.
#
# @param allow_incoming_ports TCP ports to leave open in the firewall. Defaults to none.
#
# @param block_websites Websites to block in Google Chrome and Firefox, by domain, e.g. facebook.com. A domain also blocks its subdomains. Defaults to none.
#
# @param lock_laptop Lock the users' accounts and end their sessions without deleting files, for a misplaced laptop. Set it to this laptop's own certname: any other value does nothing. Remove it and the next agent run unlocks the accounts again. Defaults to undef.
#
# @param clear_files Delete the users' files, for a lost or stolen laptop: home directories, /root, /tmp, /var/tmp and Docker's containers, images and volumes. Set it to this laptop's own certname: any other value does nothing. While it is set, every agent run deletes them again. Ubuntu and the installed software stay. Defaults to undef.
#
# @param obmondo_tools Install ClusterAid, and the tools to work on KubeAid, ClusterAid and LinuxAid: kubectl, helm, kubeseal, Go, puppet-lint, yamllint and Bundler. Debian and Ubuntu only. Defaults to false: none of them are installed. Turning it off later leaves them installed.
#
# @param noop_value Defaults to false: apply these settings also in the agent's scheduled runs, which only report.
#
# @groups security lock_after_minutes, auto_updates, block_usb, allow_usb_devices, firewall, allow_incoming_ports, block_websites, lock_laptop, clear_files
#
# @groups configuration obmondo_tools, noop_value
#
class role::workstation::developer (
  Integer[1, 60]           $lock_after_minutes   = 10,
  Boolean                  $auto_updates         = true,
  Boolean                  $block_usb            = false,
  Array[Eit_types::Usb_Id] $allow_usb_devices    = [],
  Boolean                  $firewall             = true,
  Array[Stdlib::Port]      $allow_incoming_ports = [],
  Array[Stdlib::Fqdn]      $block_websites       = [],
  Optional[String[1]]      $lock_laptop          = undef,
  Optional[String[1]]      $clear_files          = undef,
  Boolean                  $obmondo_tools        = false,
  Eit_types::Noop_Value    $noop_value           = false,
) inherits ::role::workstation {

  include eit_repos
  contain profile::workstation
}
