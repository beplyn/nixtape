{
  config,
  lib,
  pkgs,
  username,
  ...
}:

let
  # nixpkgs builds Vinegar's Wine (kombucha) privately; the MCP server must run under
  # the same Wine and prefix as Studio
  vinegarWine = lib.findFirst (p: lib.hasPrefix "wine" (p.pname or "")) null pkgs.vinegar.buildInputs;

  roblox-studio-mcp = pkgs.writeShellApplication
  {
    name = "roblox-studio-mcp";
    runtimeInputs = [ pkgs.coreutils pkgs.findutils ];
    text = ''
      data=''${VINEGAR_DIR:-''${XDG_DATA_HOME:-$HOME/.local/share}/vinegar}
      # the newest Studio Vinegar installed
      exe=$(find "$data/versions" -maxdepth 2 -name StudioMCP.exe -printf '%T@ %p\n' 2>/dev/null \
        | sort -nr | head -n1 | cut -d' ' -f2-)
      if [ -z "$exe" ]; then
        echo "roblox-studio-mcp: no StudioMCP.exe under $data/versions; start Studio through Vinegar once" >&2
        exit 1
      fi
      export WINEPREFIX="$data/prefixes/studio" WINEDEBUG=-all
      exec ${vinegarWine}/bin/wine "$exe" "$@"
    '';
  };
in
{
  options.gaming.enable = lib.mkEnableOption "Steam and game launchers";

  config = lib.mkIf config.gaming.enable
  {
    # unfree; gamemode and gamescope stay either way
    programs.steam =
    {
      enable = config.unfree.enable;
      package = pkgs.millennium-steam;
    };

    programs.gamemode =
    {
      enable = true;
      settings.general =
      {
        renice = 10;
        softrealtime = "auto";
        ioprio = 0;
        inhibit_screensaver = 1;
      };
    };
    users.users.${username}.extraGroups = [ "gamemode" ];

    # Roblox Studio under Wine, updated by Vinegar; roblox-studio-mcp runs Studio's MCP
    # server (StudioMCP.exe) over stdio in Studio's prefix. Client: `claude mcp add -s user
    # Roblox_Studio -- roblox-studio-mcp`; in Studio: Assistant > ... > Manage MCP Servers >
    # Enable Studio as MCP server.
    environment.systemPackages = [ pkgs.vinegar roblox-studio-mcp ];

    # Sober (the Roblox player) is Flathub-only, installed system-wide once Flathub is there
    systemd.services.flatpak-sober =
    {
      description = "Install Sober (Roblox) from Flathub";
      wantedBy = [ "multi-user.target" ];
      wants = [ "network-online.target" ];
      after = [ "network-online.target" "flatpak-flathub.service" ];
      requires = [ "flatpak-flathub.service" ];
      path = [ config.services.flatpak.package ];
      script = ''
        flatpak info --system org.vinegarhq.Sober >/dev/null 2>&1 && exit 0
        flatpak install --system --noninteractive flathub org.vinegarhq.Sober
      '';
      restartIfChanged = false;
      serviceConfig =
      {
        Type = "oneshot";
        Restart = "on-failure";
        RestartSec = 60;
      };
    };

    # lets gamescope renice itself
    programs.gamescope =
    {
      enable = true;
      capSysNice = true;
    };
  };
}
