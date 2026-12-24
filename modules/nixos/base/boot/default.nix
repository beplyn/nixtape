{
  config,
  lib,
  pkgs,
  subst,
  inputs,
  ...
}:

let
  # GRUB draws one mode: the primary monitor's, 1080p on hosts without monitors
  primary = lib.findFirst (m: m.primary) (lib.head (config.monitors ++ [ null ])) config.monitors;
  screen = if primary != null then { inherit (primary) width height; } else { width = 1920; height = 1080; };
in
{
  boot.loader.systemd-boot.enable = false;
  boot.loader.efi.canTouchEfiVariables = true;
  boot.loader.timeout = 3;

  boot.loader.grub =
  {
    enable = true;
    device = "nodev";
    efiSupport = true;
    # falls back when the firmware has no such mode
    gfxmodeEfi = lib.mkIf (primary != null) "${toString screen.width}x${toString screen.height},auto";
    # older generations: nixos-rebuild --rollback. 5, as every theme change makes a new ~80 MB
    # initrd (Plymouth's palette is in it) and 10 of them filled chonktop's 1 GB /boot
    configurationLimit = 5;
    # other installed OSes (Windows, other distros), found at rebuild time
    useOSProber = true;
    # anything with an EFI loader, found at boot time (USB sticks too)
    extraEntries = builtins.readFile ./grub-removable.cfg;
    # NixOS on top, the detected ones (USB sticks) below it
    extraEntriesBeforeNixOS = false;
    theme = import ./grub-theme.nix { inherit config lib pkgs subst screen inputs; };
  };

  # the NixOS installer patched in its own file, from the module's own source
  nixpkgs.overlays =
  [
    (final: prev:
    {
      # j, k and space in the menu, as well as the arrows: NixOS builds its GRUB from grub2
      grub2 = prev.grub2.overrideAttrs (old:
      {
        patches = (old.patches or [ ]) ++ [ ./grub-menu-keys.patch ];
      });

      # the installer, with exact text edits (each must match, so a NixOS change shows up as an error):
      # the generations submenu is "previous generations", each generation reads "17th gen 26-09-19 17:09"
      replaceVars = path: args:
        if baseNameOf (toString path) != "install-grub.pl" then prev.replaceVars path args
        else
        let
          edits =
          [
            {
              from = "@distroName@ - All configurations";
              to = "previous generations";
            }
            {
              from = ''addGeneration("@distroName@ - Configuration " . nrFromGen($link), " ($date - $version)", $link, $subEntryOptions, 0);'';
              to = ''
                my $gen = nrFromGen($link);
                my $ord = ($gen % 100 >= 11 && $gen % 100 <= 13) ? "th" : ($gen % 10 == 1) ? "st" : ($gen % 10 == 2) ? "nd" : ($gen % 10 == 3) ? "rd" : "th";
                my $when = strftime("%y-%m-%d %H:%M", localtime(lstat($link)->mtime));
                addGeneration("$gen$ord gen", " $when", $link, $subEntryOptions, 0);'';
            }
          ];
          patched = builtins.foldl' (s: e:
            if prev.lib.hasInfix e.from s then builtins.replaceStrings [ e.from ] [ e.to ] s
            else throw "installer changed: '${e.from}' not found")
            (builtins.readFile path) edits;
        in
        prev.replaceVars (prev.writeText "install-grub.pl" patched) args;
    })
  ];

  # the boot menu in a window, to look at the theme without rebooting
  environment.systemPackages =
  [
    (import ./grub-preview.nix
    {
      inherit pkgs subst screen;
      theme = config.boot.loader.grub.theme;
    })
  ];
}
