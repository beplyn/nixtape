# Third-party files the dotfiles use but don't hold: share/dotfiles-assets/<path under ~>, each a
# link to the store. install.sh links them into ~ (copies the ones in .copies, which get written to).
{
  gaming ? false,
  headless ? false,
  inputs,
  lib,
  pkgs,
  sine,
}:

let
  # Sine's engine in a profile's chrome/JS, as Zen's and LibreWolf's modules laid it out
  sineJS = pkgs.runCommand "sine-js" { nativeBuildInputs = [ pkgs.jq ]; } ''
    cp -r ${sine.manager}/src $out
    chmod -R u+w $out
    cp -r ${sine.manager}/locales $out/locales
    jq '.updates[0]' ${sine.manager}/engine.json > $out/engine.json
  '';
  sineUtils = "${sine.bootloader}/profile/utils";

  # without root.css (`theme` writes it) and with no background, which was a remote image
  # loaded on every steamcommunity page
  spacetheme = pkgs.runCommand "spacetheme-for-steam" { } ''
    cp -r ${inputs.spacetheme} $out
    chmod -R u+w $out
    rm -f $out/src/css/root.css
    : > $out/src/css/custom/customBackground.css
  '';

  # Millennium plugins, from their release zips
  millenniumPlugins =
  {
    extendium = pkgs.fetchzip
    {
      url = "https://github.com/BossSloth/Extendium/releases/download/v2.0.5/extendium-2.0.5.zip";
      hash = "sha256-xLgXWSU06onhi5JACcxbTh3qrgVqtkNRco1dbvcWLtk=";
    };
    hltb-for-millennium = pkgs.fetchzip
    {
      url = "https://github.com/jcdoll/hltb-millennium-plugin/releases/download/v2.3.0/hltb-for-millennium-2.3.0.zip";
      hash = "sha256-OTL60eBpinffKqAVAWMwPKJKxBvf1DzSUnZY4yGuEfY=";
    };
  };

  links =
    lib.optionalAttrs (!headless)
    {
      ".config/zen/default/chrome/JS" = sineJS;
      ".config/zen/default/chrome/utils" = sineUtils;
      ".librewolf/default/chrome/JS" = sineJS;
      ".librewolf/default/chrome/utils" = sineUtils;
    }
    // lib.optionalAttrs gaming (
      { ".local/share/Steam/millennium/themes/SpaceTheme for Steam" = spacetheme; }
      // lib.mapAttrs' (name: src: lib.nameValuePair ".local/share/millennium/plugins/${name}" src) millenniumPlugins
    );

  # `theme` writes root.css into it
  copies = lib.optional gaming ".local/share/Steam/millennium/themes/SpaceTheme for Steam";
in
pkgs.runCommand "dotfiles-assets" { } ''
  root=$out/share/dotfiles-assets
  mkdir -p $root
  ${lib.concatLines (lib.mapAttrsToList (path: src: ''
    mkdir -p "$root/$(dirname ${lib.escapeShellArg path})"
    ln -s ${src} "$root/"${lib.escapeShellArg path}
  '') links)}
  printf '%s\n' ${lib.escapeShellArgs (lib.attrNames links)} > $root/.links
  printf '%s\n' ${lib.escapeShellArgs copies} > $root/.copies
''
