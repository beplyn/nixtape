{
  config,
  lib,
  pkgs,
  subst,
  inputs,
  ...
}:

let
  cfg = config.encryption;

  # Stylix monospace, regular
  plymouthFont = pkgs.runCommand "plymouth-font.ttf" { } ''
    font="$(find ${config.stylix.fonts.monospace.package} -name '*Regular.ttf' | sort | head -n1)"
    if [ -z "$font" ]; then
      font="$(find ${config.stylix.fonts.monospace.package} -name '*.ttf' | sort | head -n1)"
    fi
    cp "$font" "$out"
  '';
in
{
  options.encryption =
  {
    enable = lib.mkOption
    {
      type = lib.types.bool;
      default = true;
      description = "LUKS-encrypted root, unlocked from a palette-themed Plymouth prompt.";
    };

    device = lib.mkOption
    {
      type = lib.types.str;
      default = "/dev/disk/by-partlabel/nixtape-crypt";
      description = "The LUKS container holding the root filesystem.";
    };
  };

  config = lib.mkIf cfg.enable
  {
    boot.initrd.luks.devices.cryptroot =
    {
      inherit (cfg) device;
      allowDiscards = true;
      bypassWorkqueues = true;
      # retry forever, no emergency shell
      crypttabExtraOpts = [ "tries=0" ];
    };

    console.earlySetup = true;

    fileSystems."/" =
    {
      device = lib.mkDefault "/dev/mapper/cryptroot";
      fsType = lib.mkDefault config.disks.rootFsType;
    };

    boot.plymouth =
    {
      enable = true;
      font = "${plymouthFont}";
      theme = "palette";
      themePackages =
      [
        (import ./plymouth-theme.nix { inherit config lib pkgs subst inputs; fontFile = plymouthFont; })
      ];
    };
    stylix.targets.plymouth.enable = false;

    boot.consoleLogLevel = 3;
    boot.kernelParams =
    [
      "quiet"
      "splash"
      "udev.log_level=3"
      "rd.systemd.show_status=auto"
    ];
  };
}
