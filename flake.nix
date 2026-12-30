{
  description = "3-node HA NixOS homelab — embedded-etcd k3s + CloudNativePG + ArgoCD";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    disko = {
      url = "github:nix-community/disko";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    sops-nix = {
      url = "github:Mic92/sops-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs =
    {
      self,
      nixpkgs,
      disko,
      sops-nix,
      ...
    }:
    let
      system = "x86_64-linux";
      pkgs = nixpkgs.legacyPackages.${system};

      mkNode =
        name:
        nixpkgs.lib.nixosSystem {
          inherit system;
          modules = [
            ./hosts/${name}/configuration.nix
            ./hosts/${name}/disko.nix
            ./modules/sops.nix
            disko.nixosModules.disko
            sops-nix.nixosModules.sops
          ];
        };
    in
    {
      # All 3 nodes participate as k3s control-plane servers (3-node embedded etcd quorum).
      nixosConfigurations = {
        node1 = mkNode "node1"; # Intel N100  — etcd 3rd voter + USB archive mount
        node2 = mkNode "node2"; # Ryzen 5850U — clusterInit server + primary compute
        node3 = mkNode "node3"; # Ryzen 5825U — server + primary compute
      };

      # `nix flake check` evaluates every host closure and runs lockout-guard assertions.
      checks.${system} = {
        node1-toplevel = self.nixosConfigurations.node1.config.system.build.toplevel;
        node2-toplevel = self.nixosConfigurations.node2.config.system.build.toplevel;
        node3-toplevel = self.nixosConfigurations.node3.config.system.build.toplevel;
      };

      formatter.${system} = pkgs.nixfmt-rfc-style;
    };
}
