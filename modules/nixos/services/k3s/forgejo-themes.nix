# Forgejo theme CSS: a theme-<name>.css per lib/themes.nix scheme, from its base16
# palette (forgejo-themes/gen.py). Adding a scheme needs nothing else.
{ pkgs, themeTable }:

let
  themes = builtins.mapAttrs (_: t: { inherit (t) scheme; primary = t.primary or null; }) themeTable;
  themesJson = pkgs.writeText "forgejo-themes.json" (builtins.toJSON themes);
in
pkgs.runCommand "forgejo-themes"
{
  nativeBuildInputs = [ (pkgs.python3.withPackages (p: [ p.pyyaml ])) ];
}
''
  python3 ${./forgejo-themes/gen.py} ${pkgs.base16-schemes}/share/themes ${themesJson} $out
''
