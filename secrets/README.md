# Secrets (sops-nix + age)

No plaintext secrets are ever committed to Git. In production, each `*.yaml`
file in this directory is encrypted with `sops` + `age` using the public key
in `../.sops.yaml` and decrypted at host activation via `/var/lib/sops-nix/key.txt`.

This public snapshot ships sanitized `*.yaml.example` templates showing the
exact secret structure expected by the NixOS modules:

- `k3s-token.yaml.example` — shared k3s cluster join token (all 3 HA servers)
- `tailscale-auth-key.yaml.example` — reusable Tailscale auth key (all 3 hosts)

In-cluster workload secrets (API keys, S3/R2 Barman Cloud credentials for
CloudNativePG PITR) are managed under `gitops/` as `sops`-encrypted manifests.
