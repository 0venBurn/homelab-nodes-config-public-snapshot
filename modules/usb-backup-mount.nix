# node1 only: safe UUID mount for the 1 TB external USB cold-archive disk.
# Mounted with nofail so an unplugged drive never blocks boot, and deliberately
# excluded from hosts/node1/disko.nix so reinstalls never wipe it.
{
  fileSystems."/mnt/backups" = {
    device = "/dev/disk/by-uuid/00000000-0000-0000-0000-000000000000";
    fsType = "ext4";
    options = [
      "nofail"
      "x-systemd.device-timeout=10"
    ];
  };
}
