# Homelab — Declarative 3-Node HA NixOS + k3s + CloudNativePG + GitOps

> **Public architecture snapshot** representing the target end-state of a
> 3-node bare-metal homelab platform. All SSH keys, age keys, Tailscale IPs,
> disk IDs, and secret templates are sanitized placeholders.

## Target Architecture

All three bare-metal hosts run declarative **NixOS** (built from a single flake,
partitioned with `disko`, secrets managed with `sops-nix`) and form a **3-server
HA k3s cluster** with embedded etcd. Every in-cluster service — including a
replicated PostgreSQL cluster via **CloudNativePG** — is reconciled by **ArgoCD**
from Git.

```
Developer / CI
   │ Tailscale mesh (Zero Trust — zero public admin endpoints)
   ▼
┌────────────────────────────────────────────────────────────────────────────┐
│                    3-Server HA k3s Cluster (Embedded etcd)                 │
│                                                                            │
│  ┌──────────────────────┐  ┌──────────────────────┐  ┌──────────────────┐  │
│  │ node2 (Ryzen 16C/27G)│  │ node3 (Ryzen 16C/27G)│  │ node1 (N100 4C)  │  │
│  │ k3s server (init)    │◄►│ k3s server           │◄►│ k3s server       │  │
│  │ tier=ryzen           │  │ tier=ryzen           │  │ tier=n100        │  │
│  │                      │  │                      │  │                  │  │
│  │ • CNPG Primary (RW)  │══│ • CNPG Standby (RO)  │  │ • etcd quorum    │  │
│  │ • ArgoCD / Grafana   │  │ • Website            │  │   3rd voter      │  │
│  │ • Prometheus         │  │ • Forgejo            │  │ • USB cold disk  │  │
│  └──────────┬───────────┘  └──────────────────────┘  └──────────────────┘  │
│             │ Continuous WAL archiving + nightly base backups (PITR)       │
└─────────────┼──────────────────────────────────────────────────────────────┘
              ▼
     Off-site S3 / R2 Object Storage (Barman Cloud, 14-day retention)
```

### Node Inventory & Hardware-Aware Scheduling

| Node | Hardware | Storage | Cluster Role | Scheduling Label |
|---|---|---|---|---|
| **node2** | AMD Ryzen 5850U (16C / 27 GB) | 512 GB NVMe | k3s Server (`clusterInit`) + Primary Compute | `hardware-tier=ryzen` |
| **node3** | AMD Ryzen 5825U (16C / 27 GB) | 512 GB NVMe | k3s Server + Primary Compute | `hardware-tier=ryzen` |
| **node1** | Intel N100 (4C / 15 GB) | 512 GB SATA SSD + 1 TB USB | k3s Server (etcd 3rd voter) + USB archive mount | `hardware-tier=n100` |

CloudNativePG uses `nodeAffinity` (`hardware-tier=ryzen`) combined with
`podAntiAffinityType: required` so the primary and standby database pods run on
the two high-memory Ryzen nodes and **never co-locate on the same host**, while
`node1` provides the third Raft voter required for etcd quorum.

## Key Architectural Decisions & Tradeoffs

| Decision | Choice | Why (and Tradeoff) |
|---|---|---|
| **Control Plane** | 3-server HA k3s (embedded etcd) | Raft quorum (`⌊N/2⌋ + 1 = 2`) survives any single-node hardware failure. All 3 share home power/WAN, so this targets host failure and rolling OS upgrades — not site DR. |
| **Database** | CloudNativePG (`Cluster`, 2 instances) | Automated failover (`-rw` Service follows primary), native Prometheus PodMonitor, and Barman Cloud WAL archiving for Point-in-Time Recovery (PITR). |
| **Backups (3-2-1)** | Streaming replica + off-site S3/R2 WAL + USB cold archive | **Replication is not backup** (a bad `DROP TABLE` replicates immediately). PITR in off-site object storage handles logical corruption and site loss; USB gives an air-gapped local copy. |
| **Host Config** | NixOS Flakes + `disko` + `sops-nix` | Atomic, reproducible OS generations with instant rollback (`nixos-rebuild switch --rollback`), replacing imperative Ansible drift. |
| **Lockout Prevention** | `modules/lockout-guard.nix` | Build-time Nix assertion that fails evaluation if a config lacks a remote path to root (SSH key + usable sudo or root SSH). |
| **Disk Safety** | `/dev/disk/by-id/...` in `disko` | Prevents kernel device re-enumeration (`/dev/sda` vs `/dev/sdb`) from wiping the wrong disk. `node1`'s USB disk is excluded from `disko` and mounted by UUID with `nofail`. |
| **Cluster Delivery** | ArgoCD App-of-Apps + immutable digests | Strict separation of ownership: NixOS owns hosts & k3s; ArgoCD owns everything inside Kubernetes. App CI never holds `kubeconfig` — it opens a reviewed PR bumping `@sha256:...`. |
| **Network Access** | Tailscale mesh (`tailscale0`) | Zero public admin endpoints (SSH, k3s API, ArgoCD, Grafana). GitHub Actions joins ephemerally via OAuth (`tailscale/github-action@v3`). |

## Ownership Boundaries & CI/CD Flow

In production, concerns are split across three repositories so **no two tools
ever manage the same resource** (this snapshot combines the NixOS and GitOps
layers under one tree for easy review):

```
App Repo (CI)                   Host Repo (homelab)             Apps Repo (homelab-apps)
─────────────────────────────   ─────────────────────────────   ─────────────────────────────
push main                       push main                       PR merged to main
  → unit tests                    → validate: build all 3         → ArgoCD detects commit
  → build & push GHCR               NixOS closures + lockout        → sync-wave -1: CNPG
    @sha256:<digest>                guard + kubeconform             → sync-wave  0: postgres,
  → open digest-bump PR ──────►   → rolling Tailscale deploy:         observability, apps
    in homelab-apps                 node2 → node3 → node1
                                    (verify etcd + CNPG health
                                     between each host)
```

Workflows in `.github/workflows/` *(all set to `workflow_dispatch` in this
public snapshot so pushing does not trigger CI without production secrets)*:
- `validate.yml` — PR gate: `nix fmt -- --check`, builds all 3 NixOS host
  toplevel closures (enforcing `lockout-guard`), and validates all Kustomize,
  ArgoCD, CNPG, and PrometheusRule manifests with `kubeconform`.
- `deploy-hosts.yml` — Rolling NixOS fleet CD over Tailscale OAuth
  (`node2 → node3 → node1`) with `kubectl wait` and CNPG cluster health checks
  between switches.
- `app-ci-example.yml` — Reference app CI publishing immutable GHCR digests
  and proposing reviewed GitOps PRs.

## Repository Layout

```
.
├── .github/workflows/          # PR validation, rolling NixOS CD, app CI reference
├── .sops.yaml                  # sops + age encryption rules (placeholder key)
├── flake.nix                   # NixOS flake: node1, node2, node3 + flake checks
├── hosts/
│   ├── node1/                  # k3s server (etcd voter, tier=n100) + USB mount
│   ├── node2/                  # k3s server (clusterInit, tier=ryzen)
│   └── node3/                  # k3s server (tier=ryzen)
├── modules/
│   ├── common.nix              # Base OS, SSH, Tailscale, firewall, Nix GC
│   ├── lockout-guard.nix       # Build-time assertion preventing remote lockout
│   ├── sops.nix                # sops-nix age key wiring
│   ├── k3s-server.nix          # Shared HA k3s server module (embedded etcd)
│   └── usb-backup-mount.nix    # Safe UUID/nofail mount for node1's USB archive
├── secrets/                    # Sanitized *.example secret templates
└── gitops/                     # ArgoCD App-of-Apps + Kubernetes workloads
    ├── bootstrap/root-app.yaml
    ├── apps/                   # cloudnative-pg, postgres, observability, website, forgejo
    └── workloads/
        ├── postgres/           # CNPG Cluster + ScheduledBackup + Barman S3 creds template
        ├── observability/      # kube-prometheus-stack values + CNPG/node alert rules
        └── website/            # Deployment + Service + Traefik/TLS Ingress
```
