# NixOS logomark in the scheme's accents: $logo/logo.{png,svg} (fastfetch, LUKS, forgejo).
{ lib, pkgs, themeName, themeTable, ... }:

let
  # own accents, not the primary, which would merge blue and purple
  scheme = "${pkgs.base16-schemes}/share/themes/${themeTable.${themeName}.scheme}.yaml";

  logoSrc = pkgs.fetchurl
  {
    url = "https://brand.nixos.org/logos/nixos-logomark-rainbow-gradient-recommended.svg";
    hash = "sha256-7ocmPegGstz/0Mp2LCstJ6mPeq3lqvvx4dU9J28Hr5g=";
  };

  # each rainbow gradient, by its stop colours, to a base16 accent
  families =
  [
    { from = [ "#9e0000" "#af0000" "#c10100" ]; base = "base08"; }
    { from = [ "#dc5500" "#ee5e00" "#ff6705" ]; base = "base09"; }
    { from = [ "#db9917" "#eca412" "#fdb00b" ]; base = "base0A"; }
    { from = [ "#007f2d" "#008d34" "#029b3b" ]; base = "base0B"; }
    { from = [ "#0270a8" "#007cba" "#0088cc" ]; base = "base0D"; }
    { from = [ "#452397" "#4f2da8" "#5a37bb" ]; base = "base0E"; }
  ];

  recolour = lib.concatMapStringsSep " " (f: lib.concatMapStringsSep " " (h:
    "-e \"s/${h}/$(yq -r .palette.${f.base} ${scheme})/g\"") f.from) families;

  logo = pkgs.runCommand "nixos-logo"
  {
    nativeBuildInputs = [ pkgs.imagemagick pkgs.yq-go ];
  }
  ''
    mkdir -p $out
    sed ${recolour} ${logoSrc} > $out/logo.svg
    # crop the artboard viewBox to the mark
    canvas=$(magick -background none $out/logo.svg -format '%w %h' info:)
    box=$(magick -background none $out/logo.svg -format '%@' info:)
    vb=$(sed -n 's/.*viewBox="\([^"]*\)".*/\1/p' $out/logo.svg)
    view=$(awk -v c="$canvas" -v b="$box" -v vb="$vb" 'BEGIN {
      split(c, C, " "); split(b, B, /[x+]/); split(vb, V, " ")
      s = C[1] / V[3]
      printf "%.4f %.4f %.4f %.4f", V[1] + B[3] / s, V[2] + B[4] / s, B[1] / s, B[2] / s
    }')
    sed -i "s|viewBox=\"[^\"]*\"|viewBox=\"$view\"|" $out/logo.svg
    magick -background none -density 600 $out/logo.svg -trim +repage -resize 256x256 PNG32:$out/logo.png
  '';
in
{
  options.themes.logo = lib.mkOption
  {
    type = lib.types.package;
    readOnly = true;
    description = "The NixOS logomark as logo.png and logo.svg, in the scheme's accents.";
  };

  config.themes.logo = logo;
}
