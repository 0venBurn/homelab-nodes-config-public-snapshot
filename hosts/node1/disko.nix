# Declarative partitioning for node1's internal 512 GB SATA SSD.
# Always reference by /dev/disk/by-id/... so kernel device enumeration changes
# can never wipe the wrong disk. The 1 TB USB backup disk is deliberately
# excluded from disko and mounted via UUID in modules/usb-backup-mount.nix.
{
  disko.devices.disk.main = {
    type = "disk";
    device = "/dev/disk/by-id/ata-SSD_512GB_EXAMPLE_NODE1";
    content = {
      type = "gpt";
      partitions = {
        ESP = {
          size = "1G";
          type = "EF00";
          content = {
            type = "filesystem";
            format = "vfat";
            mountpoint = "/boot";
            mountOptions = [ "umask=0077" ];
          };
        };
        root = {
          size = "100%";
          content = {
            type = "filesystem";
            format = "ext4";
            mountpoint = "/";
          };
        };
      };
    };
  };
}
