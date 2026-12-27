# App stylesheets from the Stylix palette (config.themes.palette): each <app>.css here is a
# template, its @name@ placeholders filled from `vars`. Switching theme rebuilds them all.
{ config, lib, pkgs, subst }:

let
  colour = import ../../../../../lib/colour.nix { inherit lib; };
  p = config.themes.palette;

  # below background, for the darkest steps
  black = colour.mix 70 p.background "#000000";
  ramp = colour.ramp p.brightest black;

  # neutrals, 050 lightest: the base16 greys in order
  gray =
  {
    "050" = p.brightest;
    "100" = p.bright;
    "200" = p.foreground;
    "300" = colour.mix 50 p.foreground p.subtext;
    "400" = p.subtext;
    "500" = colour.mix 50 p.subtext p.muted;
    "600" = p.muted;
    "700" = p.surface;
    "800" = p.mantle;
    "900" = p.background;
    "950" = black;
  };

  ramps =
    { inherit gray; }
    // lib.genAttrs [ "primary" "red" "orange" "yellow" "green" "cyan" "blue" "purple" ] (n: ramp p.${n});

  # every colour as hex, plus @x.rgb@ "r g b", @x.rgbc@ "r, g, b", @x.hsl@ "H S% L%",
  # @x.hslc@ "H, S%, L%" and @x.h@/@x.s@/@x.l@ (bare numbers)
  formats = name: hex:
    let
      c = colour.channels hex;
      hsl = colour.hsl hex;
    in
    {
      ${name} = hex;
      "${name}.rgb" = lib.concatMapStringsSep " " toString c;
      "${name}.rgbc" = colour.rgb hex;
      "${name}.hsl" = "${hsl.h} ${hsl.s}% ${hsl.l}%";
      "${name}.hslc" = "${hsl.h}, ${hsl.s}%, ${hsl.l}%";
      "${name}.h" = hsl.h;
      "${name}.s" = hsl.s;
      "${name}.l" = hsl.l;
    };

  colours = p // { inherit black; }
    // lib.concatMapAttrs (r: steps: lib.mapAttrs' (s: v: lib.nameValuePair "${r}.${s}" v) steps) ramps;

  # Tailwind v3 colour classes, retargeted to the ramps (Gatus): plain ones and dark: ones
  tailwind =
    let
      names = { gray = "gray"; slate = "gray"; green = "green"; red = "red"; yellow = "yellow"; blue = "primary"; orange = "orange"; };
      props = { bg = "background-color"; text = "color"; border = "border-color"; };
      steps = lib.attrNames gray;
      # Tailwind writes 050 as 50
      tw = s: if s == "050" then "50" else s;
    in
    lib.concatStrings (lib.flatten (lib.mapAttrsToList (n: r: lib.mapAttrsToList (k: prop: map (s:
      let v = ramps.${r}.${s};
      in
      "html .${k}-${n}-${tw s}{${prop}:${v}}"
      + "html.dark .dark\\:${k}-${n}-${tw s}{${prop}:${v}}\n") steps) props) names));

  vars = lib.concatMapAttrs formats colours // { inherit tailwind; };

  # a template here, filled in
  render = file: subst vars (builtins.readFile ./${file});
  css = name: render "${name}.css";

  # what nginx serves at /_theme/ on every host: the stylesheets, wallpaper and logo
  sheets = lib.filter (lib.hasSuffix ".css") (lib.attrNames (builtins.readDir ./.));
  wallpaper = import ../../../../theme/wallpaper.nix { inherit config pkgs; };
  assets = pkgs.runCommand "k3s-theme-assets"
  {
    nativeBuildInputs = [ pkgs.imagemagick ];
  }
  (''
    mkdir $out
    cp ${config.themes.logo}/logo.svg ${config.themes.logo}/logo.png $out/
    magick ${wallpaper} -resize 1920x1080 -quality 85 $out/wallpaper.webp
  ''
  + lib.concatMapStrings (f: "cp ${pkgs.writeText f (css (lib.removeSuffix ".css" f))} $out/${f}\n") sheets);
in
{
  inherit vars render css assets;
  # changes with any asset, so browsers fetch new ones after a theme switch
  version = builtins.substring 11 8 "${assets}";
}
