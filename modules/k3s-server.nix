# Shared 3-server HA k3s control-plane module (embedded etcd).
#   - Bootstrap node (node2) sets: services.k3s.clusterInit = true;
#   - Joining servers (node1, node3) set: services.k3s.serverAddr = "https://192.168.0.105:6443";
{
  config,
  lib,
  pkgs,
  ...
}:
{
  sops.secrets.k3s-token = {
    sopsFile = ../secrets/k3s-token.yaml;
    owner = "root";
    group = "root";
    mode = "0400";
  };

  services.k3s = {
    enable = true;
    role = "server";
    clusterInit = lib.mkDefault false;
    tokenFile = config.sops.secrets.k3s-token.path;
    # Host-specific flags (--flannel-iface, --node-ip, --tls-san, --node-label)
    # are declared in hosts/<node>/configuration.nix.
  };

  environment.systemPackages = with pkgs; [
    k3s
    kubectl
    kubernetes-helm
  ];

  # Kubernetes API (6443), embedded etcd client/peer (2379-2380),
  # kubelet (10250), and flannel VXLAN (8472/udp).
  networking.firewall.allowedTCPPorts = [
    6443
    2379
    2380
    10250
  ];
  networking.firewall.allowedUDPPorts = [ 8472 ];
}
