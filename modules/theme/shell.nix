# Shell look: palette colours as GTK named colours.
{ config, lib, ... }:

let
  fonts = config.stylix.fonts;
  readOnly =
    type: description:
    lib.mkOption
    {
      inherit type description;
      readOnly = true;
    };
in
{
  options.themes.shell =
  {
    radius = readOnly lib.types.int "Corner radius of cards and panels, in pixels.";
    innerRadius = readOnly lib.types.int "Corner radius of buttons, inputs and tiles, in pixels.";
    glass = readOnly lib.types.float "Panel and bar opacity; Hyprland blurs what shows through.";
    barHeight = readOnly lib.types.int "Height of the top bar, in pixels; panels hang below it.";
    windowGaps = readOnly lib.types.int "Gap between tiled windows, in pixels.";
    gaps = readOnly lib.types.int "Gap between windows and screen edges, and around the bar and panels, in pixels.";
    border = readOnly lib.types.int "Window border width, in pixels.";
    blurSize = readOnly lib.types.int "Hyprland blur radius behind windows and the shell.";
    blurPasses = readOnly lib.types.int "Hyprland blur passes; more is smoother and costs more GPU.";
    shadowRange = readOnly lib.types.int "Hyprland window shadow spread, in pixels.";
    font = readOnly lib.types.str "CSS font-family list for shell surfaces.";
    fontSize = readOnly lib.types.number "Font size of bars and panels, in points.";
    popupFontSize = readOnly lib.types.number "Font size of popups and launchers, in points.";
    css = readOnly lib.types.lines "GTK @define-color block of the palette.";
  };

  config.themes.shell =
  {
    # one radius scale: cards round, controls a step tighter
    radius = 12;
    innerRadius = 8;
    glass = config.stylix.opacity.desktop;
    barHeight = 34;
    windowGaps = 2;
    gaps = 8;
    border = 2;
    blurSize = 6;
    blurPasses = 3;
    shadowRange = 30;

    font = ''"${fonts.monospace.name}", monospace'';
    fontSize = fonts.sizes.desktop;
    popupFontSize = fonts.sizes.popups;

    css = lib.concatLines (lib.mapAttrsToList (n: v: "@define-color ${n} ${v};") config.themes.palette);
  };
}
