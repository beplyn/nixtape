# Hex colour helpers for the palette templates.
{ lib }:

let
  channels = hex: map (i: lib.fromHexString (builtins.substring i 2 (lib.removePrefix "#" hex))) [ 0 2 4 ];
  toHex = cs: "#" + lib.concatMapStrings (c: lib.fixedWidthString 2 "0" (lib.toLower (lib.toHexString c))) cs;
in
{
  # "#rrggbb" -> [ r g b ]
  inherit channels;
  # [ r g b ] -> "#rrggbb"
  inherit toHex;
  # "r, g, b" for rgba()
  rgb = hex: lib.concatMapStringsSep ", " toString (channels hex);
  # mix 80 bg "#000000": 80% bg, 20% black, per channel
  mix = pct: a: b: toHex (lib.zipListsWith (x: y: (x * pct + y * (100 - pct)) / 100) (channels a) (channels b));
}
