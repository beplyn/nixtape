# Zen (the default browser) and LibreWolf (throwaway), with the add-ons forced in by policy
# and Sine's bootloader in the application; their profiles are in dotfiles/zen and dotfiles/librewolf.
{
  inputs,
  lib,
  pkgs,
}:

let
  system = pkgs.stdenv.hostPlatform.system;

  # AMO slug -> addon id; force-installed from AMO, auto-updating
  addons =
  {
    # site styles in the theme's colours, written by `theme` (docs/dotfiles.md)
    styl-us = "{7a7a4a92-a2a0-41d1-9fd7-1e92480d612d}";
    duckduckgo-for-firefox = "jid1-ZAdIEUB7XOzOJw@jetpack";
    libredirect = "7esoorv3@alefvanoon.anonaddy.me";
    duckduckgo-maps = "ddgm@de.de";
    ublock-origin = "uBlock0@raymondhill.net";
    bitwarden-password-manager = "{446900e4-71c2-419f-a6a7-df9c091e268b}";
    # for the self-hosted linkding
    linkding-extension = "{61a05c39-ad45-4086-946f-32adb0a40a9d}";
    # by JobcenterTycoon
    cookie-auto-decline = "jobcentertycoon@gmail.com";
    augmented-steam = "{1be309c5-3e4f-4b99-927d-bb500eb4fa88}";
    steam-database = "firefox-extension@steamdb.info";
    protondb-for-steam = "{30280527-c46c-4e03-bb16-2e3ed94fa57c}";
    steamartworkhubessentials = "{bb53f7e1-a291-485a-88d7-2dca7b20c3a7}";
    material-icons-for-github = "{eac6e624-97fa-4f28-9d24-c06c9b8aa713}";
    vimium-ff = "{d7742d87-e61d-4b78-b8a1-b469842139fa}";
    # browsing time to the self-hosted Wakapi (docs/wakapi.md)
    wakatimes = "addons@wakatime.com";
  };
  # on the toolbar, the rest in the extensions menu
  pinned = [ "bitwarden-password-manager" "styl-us" "duckduckgo-for-firefox" ];

  policies =
  {
    ExtensionSettings = lib.mapAttrs' (slug: id: lib.nameValuePair id
    {
      installation_mode = "force_installed";
      install_url = "https://addons.mozilla.org/firefox/downloads/latest/${slug}/latest.xpi";
      default_area = if lib.elem slug pinned then "navbar" else "menupanel";
    }) addons;
    # Bitwarden instead
    PasswordManagerEnabled = false;
  };

  # what Home Manager's browser modules did to a wrapped package
  withPolicies = extra: pkg: pkg.override (old:
  {
    cfg = old.cfg or { };
    extraPolicies = (old.extraPolicies or { }) // extra;
    pkcs11Modules = old.pkcs11Modules or [ ];
  });

  # Sine, at the zen flake's pins, so both browsers run one Sine
  sources = (lib.importJSON "${inputs.zen-browser}/sources.json").addons.sine;
  sine =
  {
    manager = pkgs.fetchFromGitHub { inherit (sources.manager) owner repo rev hash; };
    bootloader = pkgs.fetchFromGitHub { inherit (sources.bootloader) owner repo rev hash; };
  };

  # Zen as the zen flake's Home Manager module built it (hm-module/package.nix)
  zenPolicies = policies //
  {
    DisableAppUpdate = true;
    DisableTelemetry = true;
  };
  # the same file under the same name as the module's ./sine-default-prefs.js, so one store path
  defaultPrefs = builtins.path
  {
    path = "${inputs.zen-browser}/hm-module/sine-default-prefs.js";
    name = "sine-default-prefs.js";
  };
  sineConfigJs =
    pkgs.runCommand "sine-config.js" {}
    ''
      # sine-default-prefs.js exists only because Sine never applies a mod's
      # defaultValue entries outside its settings UI. Fail the build when that
      # TODO disappears, so the seed is re-examined on the sources.json bump
      # that removes it instead of silently double-applying forever.
      if ! grep -q 'TODO: Apply default preferences\.' \
        "${sine.manager}/src/core/manager.sys.mjs"; then
        echo "sine: upstream dropped the 'Apply default preferences' TODO." >&2
        echo "sine: recheck hm-module/sine-default-prefs.js -- if Sine now seeds" >&2
        echo "sine: mod defaults itself, delete it and drop this concatenation." >&2
        exit 1
      fi

      cat ${defaultPrefs} "${sine.bootloader}/program/config.js" > $out
    '';
  zenBase = (inputs.zen-browser.packages.${system}.beta-unwrapped.override
  {
    policies = zenPolicies;
    enablePrivateDesktopEntry = false;
  }).overrideAttrs (old:
  {
    postInstall = (old.postInstall or "") + ''
      for libdir in "$out"/lib/zen-bin-*; do
        chmod -R u+w "$libdir/defaults"
        install -m 644 ${sineConfigJs} "$libdir/config.js"
        install -D -m 644 \
          "${sine.bootloader}/program/defaults/pref/config-prefs.js" \
          "$libdir/defaults/pref/config-pref.js"
      done
    '';
  });
  wrapZen = import "${inputs.zen-browser}/wrap-zen.nix" pkgs.wrapFirefox;
  zen = withPolicies zenPolicies ((wrapZen zenBase { icon = "zen-browser"; }).override
  {
    extraPrefs = "";
    extraPrefsFiles = [ ];
    nativeMessagingHosts = [ ];
  });

  # LibreWolf's own icon is swapped for icons/librewolf.png (a howling wolf), as
  # librewolf-wolf in hicolor so icon themes don't cover it, at the usual sizes
  librewolfIcon = pkgs.runCommand "librewolf-wolf-icon" { nativeBuildInputs = [ pkgs.imagemagick ]; } ''
    for size in 16 22 24 32 48 64 128 256 512; do
      dir=$out/share/icons/hicolor/''${size}x''${size}/apps
      mkdir -p $dir
      magick ${./icons/librewolf.png} -resize ''${size}x''${size} $dir/librewolf-wolf.png
    done
  '';

  # librewolf.cfg is LibreWolf's autoconfig; Sine's bootloader is appended to it
  librewolf = withPolicies policies (pkgs.librewolf.override (old:
  {
    icon = "librewolf-wolf";
    extraPrefsFiles = old.extraPrefsFiles or [ ] ++ [ "${sine.bootloader}/program/config.js" ];
    extraAutoConfig = (old.extraAutoConfig or "") + ''
      pref("general.config.sandbox_enabled", false);
    '';
  }));
in
{
  inherit zen librewolf librewolfIcon sine;
}
