# Hex colour helpers for the palette templates.
{ lib }:

let
  channels = hex: map (i: lib.fromHexString (builtins.substring i 2 (lib.removePrefix "#" hex))) [ 0 2 4 ];
  toHex = cs: "#" + lib.concatMapStrings (c: lib.fixedWidthString 2 "0" (lib.toLower (lib.toHexString c))) cs;

  # one decimal, as text: 12.34 -> "12.3"
  dec = x:
    let n = builtins.floor (x * 10 + 0.5);
    in "${toString (n / 10)}.${toString (lib.mod n 10)}";

  # { h s l }: hue in degrees, saturation and lightness in percent
  hsl = hex:
    let
      cs = map (c: c / 255.0) (channels hex);
      r = builtins.elemAt cs 0;
      g = builtins.elemAt cs 1;
      b = builtins.elemAt cs 2;
      hi = lib.max (lib.max r g) b;
      lo = lib.min (lib.min r g) b;
      d = hi - lo;
      l = (hi + lo) / 2;
      s = if d == 0 then 0.0 else d / (1 - (if 2 * l - 1 < 0 then 1 - 2 * l else 2 * l - 1));
      h0 =
        if d == 0 then 0.0
        else if hi == r then (g - b) / d
        else if hi == g then (b - r) / d + 2
        else (r - g) / d + 4;
      h = (if h0 < 0 then h0 + 6 else h0) * 60;
    in
    { h = dec h; s = dec (s * 100); l = dec (l * 100); };

  mix = pct: a: b: toHex (lib.zipListsWith (x: y: (x * pct + y * (100 - pct)) / 100) (channels a) (channels b));
in
{
  # "#rrggbb" -> [ r g b ]
  inherit channels;
  # [ r g b ] -> "#rrggbb"
  inherit toHex;
  # "r, g, b" for rgba()
  rgb = hex: lib.concatMapStringsSep ", " toString (channels hex);
  # mix 80 bg "#000000": 80% bg, 20% black, per channel
  inherit mix;
  # { h s l } as text, e.g. { h = "217.0"; s = "91.9"; l = "75.9"; }
  inherit hsl;

  # a Tailwind-style 050..950 scale for a dark theme: 400 is the colour itself, lower
  # steps mix toward light, higher ones toward dark
  ramp = light: dark: c:
  {
    "050" = mix 20 c light;
    "100" = mix 40 c light;
    "200" = mix 60 c light;
    "300" = mix 80 c light;
    "400" = c;
    "500" = mix 85 c dark;
    "600" = mix 70 c dark;
    "700" = mix 55 c dark;
    "800" = mix 40 c dark;
    "900" = mix 28 c dark;
    "950" = mix 18 c dark;
  };
}
