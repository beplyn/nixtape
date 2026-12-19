# The live ISO: the desktop (Hyprland, the shell, the theme) on no particular machine, booted from
# a USB stick, with install.sh to put any host on the disk (docs/iso.md). Built by the flake's
# packages.x86_64-linux.iso and released twice a week (.forgejo/workflows/iso.yml).
{
  config,
  lib,
  pkgs,
  modulesPath,
  inputs,
  username,
  themeName,
  ...
}:

let
  home = config.users.users.${username}.home;
  # the repo this ISO was built from; copied into ~ at boot, as the store copy is read-only
  checkout = "${home}/Projects/.config/nixtape";
in
{
  imports =
  [
    "${modulesPath}/installer/cd-dvd/iso-image.nix"
    # the rescue tools of the NixOS installer (ddrescue, testdisk, sdparm, ...)
    "${modulesPath}/profiles/base.nix"
  ];

  networking.hostName = "nixtape";

  image.baseName = lib.mkForce "nixtape-live-${themeName}";
  isoImage =
  {
    volumeID = "NIXTAPE_LIVE";
    makeEfiBootable = true;
    makeUsbBootable = true;
    # the installed systems' GRUB look
    grubTheme = config.boot.loader.grub.theme;
  };

  # the stick's own filesystems, not the nixtape-* partitions
  swapDevices = lib.mkImageMediaOverride [ ];
  fileSystems = lib.mkImageMediaOverride config.lib.isoFileSystems;
  boot.initrd.luks.devices = lib.mkImageMediaOverride { };
  encryption.enable = false;
  # long enough to pick "copy to RAM" in the stick's boot menu
  boot.loader.timeout = lib.mkForce 10;

  # anyone can download it: no unfree software in it (install.sh asks again per host)
  unfree.enable = false;
  # the desktop and the shell tools, not the toolchains and big apps: a few GB, not 8
  userPackagesLean = true;
  # a desktop turns it on; its voices alone are 650 MB
  services.speechd.enable = lib.mkForce false;

  # logged straight in; empty password, and sudo without one, like the NixOS installer
  users.users.${username}.initialHashedPassword = "";
  security.sudo.wheelNeedsPassword = lib.mkForce false;
  services.displayManager.autoLogin =
  {
    enable = true;
    user = username;
  };

  # chonktop's prebuilt CachyOS kernel, so nixos-install doesn't compile it from here
  nix.settings =
  {
    extra-substituters = [ "https://cache.lantian.pub/lantian" ];
    extra-trusted-public-keys = [ "lantian:WVGO7vsRMSEN+h7Lp7kv6SAmrkEXgUGbbXm7jMDjBuQ=" ];
  };

  # install.sh partitions, formats and runs nixos-install when it finds this
  environment.etc."nixtape-live".text = "";
  environment.systemPackages = with pkgs;
  [
    cryptsetup
    gptfdisk
    parted
    dosfstools
    e2fsprogs
    btrfs-progs
  ];

  # the dotfiles stowed before the desktop starts, from a writable copy of the repo
  systemd.services.nixtape-live-home =
  {
    description = "Stow the dotfiles for the live session";
    wantedBy = [ "display-manager.service" ];
    before = [ "display-manager.service" ];
    path = [ "/run/wrappers" "/run/current-system/sw" "/etc/profiles/per-user/${username}" ];
    environment.HOME = home;
    serviceConfig =
    {
      Type = "oneshot";
      RemainAfterExit = true;
      User = username;
      Group = "users";
    };
    script = ''
      if [ ! -e ${checkout}/flake.nix ]; then
        mkdir -p ${checkout}
        # the store's modes (scripts stay executable), made writable
        cp -rT ${inputs.self} ${checkout}
        chmod -R u+w ${checkout}
      fi
      ${checkout}/dotfiles/install.sh --no-nix --theme ${themeName} || true
    '';
  };

  system.stateVersion = "27.05";
}
