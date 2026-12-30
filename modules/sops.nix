# sops-nix wiring: secrets are decrypted at host activation using the age key
# provisioned to /var/lib/sops-nix/key.txt during nixos-anywhere install.
{
  sops.age.keyFile = "/var/lib/sops-nix/key.txt";
}
