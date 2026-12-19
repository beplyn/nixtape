# One host/theme system; specialArgs reach every module.
{
  inputs,
  username,
  email,
  # hoststop serves it; the other hosts are its clients
  domain,
  # this repo's https URL
  repo,
  # hoststop's static LAN address, gateway and subnet; empty elsewhere
  lan,
  # wg0 public keys by host name, from the vars file; empty until filled in
  wgKeys,
  # public profile names (leetcode, typemonkey) for the dashboard streaks
  accounts,
  # every theme in the flake, for the rebuild shortcuts
  themes,
  # per-theme data, see lib/themes.nix
  themeTable,
}:

# dir: the host's modules, hosts/<name> unless given (the live ISO's are in iso/)
{
  hostname,
  themeName,
  dir ? ../hosts + "/${hostname}",
}:

let
  inherit (inputs) nixpkgs;
  # optional <dir>/meta.nix: headless (docs/layout.md)
  metaFile = dir + "/meta.nix";
  meta = if builtins.pathExists metaFile then import metaFile else { };
  headless = meta.headless or false;
  # <dir>/facter.json: what install.sh's nixos-facter found on the machine (docs/disks.md)
  facterFile = dir + "/facter.json";
  hardware =
    if builtins.pathExists facterFile then
      { hardware.facter.reportPath = facterFile; }
    else
      # no report yet: every boot driver and both microcodes, like the installer ISO
      {
        hardware.enableAllHardware = true;
        hardware.cpu.intel.updateMicrocode = nixpkgs.lib.mkDefault true;
        hardware.cpu.amd.updateMicrocode = nixpkgs.lib.mkDefault true;
      };
  # https://<host>/<owner>/<name>.git
  forgejoHost = builtins.head (builtins.match "https?://([^/]+)/.*" repo);
  specialArgs =
  {
    inherit
      inputs
      username
      email
      domain
      repo
      lan
      wgKeys
      accounts
      forgejoHost
      themes
      themeTable
      themeName
      headless
      ;
    subst = import ./subst.nix { inherit (nixpkgs) lib; };
  };
in
nixpkgs.lib.nixosSystem
{
  inherit specialArgs;
  modules =
  [
    { nixpkgs.hostPlatform = "x86_64-linux"; }
    hardware
    ../modules/nixos
    dir
    # built on our nixpkgs, whose cargo hook links -sys crates to system libs
    {
      nixpkgs.overlays =
      [
        (final: prev:
        let
          withSystemLibs = drv: libs: drv.overrideAttrs (old:
          {
            nativeBuildInputs = (old.nativeBuildInputs or [ ]) ++ [ final.pkg-config ];
            buildInputs = (old.buildInputs or [ ]) ++ libs;
          });
          system = final.stdenv.hostPlatform.system;

          # nixpkgs pins a GitHub .diff for qtutilities (syncthingtray dep) whose generated
          # output changed; same upstream commit, new hash. Drop once nixpkgs fixes it.
          fixQtutilities = qfinal: qprev:
          {
            qtutilities = qprev.qtutilities.overrideAttrs
            {
              patches =
              [
                (final.fetchpatch
                {
                  name = "fix-quick-controls-style-module-name.patch";
                  url = "https://github.com/Martchus/qtutilities/commit/4ab34adf6d8ab95cce2c49bf4ee3478eb9981fae.diff";
                  hash = "sha256-Sk1ecwlQ69jtEO1rU3oUD9qK2YQ/rPCKzpUg7iROrsk=";
                })
              ];
            };
          };
        in
        {
          netspd = withSystemLibs inputs.netspd.packages.${system}.default [ final.aws-lc ];
          # upstream player test compares EOF error strings and is flaky
          cliamp = inputs.cliamp.packages.${system}.default.overrideAttrs { doCheck = false; };

          qt6Packages = prev.qt6Packages.overrideScope fixQtutilities;
          kdePackages = prev.kdePackages.overrideScope fixQtutilities;
        })
      ];
    }
  ]
  # Steam (Millennium) only with a display
  ++ nixpkgs.lib.optional (!headless)
    { nixpkgs.overlays = [ (import ./millennium.nix) ]; }
  ++
  [
    inputs.stylix.nixosModules.stylix
    # pkgs.nur.repos.<owner>.<package>; lazy, so nothing is fetched until one is used
    { nixpkgs.overlays = [ inputs.nur.overlays.default ]; }
  ];
}
