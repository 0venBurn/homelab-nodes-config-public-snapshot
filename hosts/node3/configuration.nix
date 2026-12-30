# node3 — 192.168.0.106 — AMD Ryzen 5825U (16C / 27 GB), 512 GB NVMe.
# Joining k3s server + primary compute / CNPG standby tier.
{ ... }:
{
  imports = [
    ../../modules/common.nix
    ../../modules/k3s-server.nix
  ];

  networking.hostName = "node3";
  networking.interfaces.enp1s0 = {
    useDHCP = false;
    ipv4.addresses = [
      {
        address = "192.168.0.106";
        prefixLength = 24;
      }
    ];
  };
  networking.defaultGateway = "192.168.0.1";

  services.k3s.serverAddr = "https://192.168.0.105:6443";
  services.k3s.extraFlags = toString [
    "--flannel-iface enp1s0"
    "--node-ip 192.168.0.106"
    "--tls-san 192.168.0.106"
    "--tls-san 100.64.0.13"
    "--tls-san node3.tailnet.ts.net"
    "--node-label hardware-tier=ryzen"
  ];
}
