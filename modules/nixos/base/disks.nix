# / and /boot by fixed GPT partition names, never UUIDs (docs/disks.md): a reformatted or new
# disk needs `sudo disk-labels`, not a config edit. A host with another layout sets fileSystems.
{ config, lib, pkgs, ... }:

let
  cfg = config.disks;

  diskLabels = pkgs.writeShellApplication
  {
    name = "disk-labels";
    runtimeInputs = with pkgs; [ util-linux systemd gawk gnused ];
    text = builtins.readFile ../../../scripts/disk-labels;
  };

  # what the next boot opens or mounts by name; a missing link means it won't boot
  bootDevices = lib.filter (lib.hasPrefix "/dev/disk/by-")
  (
    map (fs: fs.device) (lib.filter (fs: fs.device != null)
      (map (m: config.fileSystems.${m}) (lib.filter (m: config.fileSystems ? ${m}) [ "/" "/boot" ])))
    ++ lib.mapAttrsToList (_: d: d.device) config.boot.initrd.luks.devices
  );
in
{
  options.disks.rootFsType = lib.mkOption
  {
    type = lib.types.str;
    default = "ext4";
    description = "Filesystem of / (inside the LUKS container on encrypted hosts); install.sh sets it when it isn't ext4.";
  };

  config =
  {
    environment.systemPackages = [ diskLabels ];

    fileSystems."/boot" =
    {
      device = lib.mkDefault "/dev/disk/by-partlabel/nixtape-boot";
      fsType = lib.mkDefault "vfat";
      options = lib.mkDefault [ "fmask=0077" "dmask=0077" ];
    };

    # encrypted hosts: encryption/default.nix mounts /dev/mapper/cryptroot
    fileSystems."/" = lib.mkIf (!config.encryption.enable)
    {
      device = lib.mkDefault "/dev/disk/by-partlabel/nixtape-root";
      fsType = lib.mkDefault cfg.rootFsType;
    };

    # refuse to install a system whose disks aren't named yet, rather than one that won't boot;
    # every switch and boot install runs it: rebuild, auto-rebuild, nixos-rebuild, install.sh
    system.preSwitchChecks.disk-names = ''
      case "''${2-}" in switch | boot | test) ;; *) exit 0 ;; esac
      missing=0
      for dev in ${lib.escapeShellArgs bootDevices}; do
        if [ ! -e "$dev" ]; then
          echo "$dev does not exist on this machine, so the new system would not boot" >&2
          missing=1
        fi
      done
      if [ "$missing" = 1 ]; then
        echo "run: sudo ${lib.getExe diskLabels}   (names the partitions; nothing else changes)" >&2
        exit 1
      fi
    '';
  };
}
