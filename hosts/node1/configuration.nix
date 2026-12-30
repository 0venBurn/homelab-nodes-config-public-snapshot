# node1 — 192.168.0.104 — Intel N100 (4C / 15 GB), 512 GB SATA SSD + 1 TB USB.
# Joins the 3-server HA k3s cluster as the 3rd embedded-etcd quorum voter.
# Labeled hardware-tier=n100 so heavy compute & CloudNativePG pods schedule
# onto the Ryzen nodes (node2/node3) by default.
{ ... }:
{
  imports = [
    ../../modules/common.nix
    ../../modules/k3s-server.nix
    ../../modules/usb-backup-mount.nix
  ];

  networking.hostName = "node1";
  networking.interfaces.enp1s0 = {
    useDHCP = false;
    ipv4.addresses = [
      {
        address = "192.168.0.104";
        prefixLength = 24;
      }
    ];
  };
  networking.defaultGateway = "192.168.0.1";

  services.k3s.serverAddr = "https://192.168.0.105:6443";
  services.k3s.extraFlags = toString [
    "--flannel-iface enp1s0"
    "--node-ip 192.168.0.104"
    "--tls-san 192.168.0.104"
    "--tls-san 100.64.0.11"
    "--tls-san node1.tailnet.ts.net"
    "--node-label hardware-tier=n100"
  ];
}
