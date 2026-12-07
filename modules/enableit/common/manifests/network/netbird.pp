# @summary Class for managing Netbird Agent
#
# @param setup_key The setup key used for authentication.
#
# @param enable Boolean to enable or disable the Netbird agent.
#
# @param noop_value Optional boolean to enable no-operation mode.
#
# @param server The HTTPS URL of the Netbird server. Defaults to 'https://netbird.obmondo.com:443'.
#
# @param version
#   The Netbird version to install. The default is the type Eit_types::Version.
#   Link to netbird client releases page: https://github.com/netbirdio/netbird/releases
#
# @example Valid Netbird client version  
#   version = "0.59.3"
#
# @param wireguard_port
#   Optional UDP port to allow for NetBird mesh WireGuard inbound (default 51820). Set to undef in Hiera (e.g. `~`)
#   to skip the mesh firewall rule when direct mesh/WG ingress is not required or policy forbids opening it.
#   If set, do not duplicate the same port via common::network::wireguard::tunnels for NetBird-owned interfaces; see profile::network::netbird.
#
# @param lan_masquerade
#   TurrisOS only. Masquerade the router's LAN into the mesh, so devices without a NetBird client
#   reach NetBird peers as the router itself, and allow forwarding between the mesh and the LAN
#   in fw4 so mesh peers can reach LAN devices. Mesh peers also need a NetBird network route for
#   the LAN subnet with this router as the routing peer.
#
# @groups authentication setup_key, enable, noop_value.
#
# @groups server_details server, version.
#
class common::network::netbird (
  Boolean                  $enable,
  Stdlib::HTTPSUrl         $server,
  Eit_types::Version       $version,
  String                   $setup_key,
  Eit_types::Noop_Value    $noop_value =  undef,
  Optional[Stdlib::Port]   $wireguard_port = 51820,
  Boolean                  $lan_masquerade = false,
) {
  include profile::network::netbird
}
