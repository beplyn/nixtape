# RGB lighting

`openrgb.enable` (chonktop) runs the OpenRGB server and keeps the LEDs on one profile,
`modules/nixos/desktop/openrgb/lighting.json`, whatever the theme.

| When                      | What loads it                                               |
|---------------------------|-------------------------------------------------------------|
| boot, server restart      | OpenRGB's startup switch, then `openrgb-profile` once detection is done |
| resume                    | OpenRGB's resume switch and a restart of `openrgb-profile`  |
| the tray GUI opens        | OpenRGB's open switch                                       |
| by hand                   | `openrgb-profile lighting`                                  |

The server's `OpenRGB.json` gets those three switches on every start; its other settings are
left as the GUI set them.

## Changing it

The repo's copy is put back on every server start, so a GUI save alone doesn't last:

1. set the colours in the tray GUI and save the profile as `lighting`
2. `cp /var/lib/OpenRGB/profiles/lighting.json modules/nixos/desktop/openrgb/`
3. commit, `rebuild`
