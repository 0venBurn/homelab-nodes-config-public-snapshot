# node2 — 192.168.0.105 — AMD Ryzen 5850U (16C / 27 GB), 512 GB NVMe.
# Bootstrap k3s server (clusterInit = true) + primary compute / CNPG tier.
{ ... }:
{
  imports = [
    ../../modules/common.nix
    ../../modules/k3s-server.nix
  ];

  networking.hostName = "node2";
  networking.interfaces.enp1s0 = {
    useDHCP = false;
    ipv4.addresses = [
      {
        address = "192.168.0.105";
        prefixLength = 24;
      }
    ];
  };
  networking.defaultGateway = "192.168.0.1";

  services.k3s.clusterInit = true;
  services.k3s.extraFlags = toString [
    "--flannel-iface enp1s0"
    "--node-ip 192.168.0.105"
    "--tls-san 192.168.0.105"
    "--tls-san 100.64.0.12"
    "--tls-san node2.tailnet.ts.net"
    "--node-label hardware-tier=ryzen"
  ];
}
