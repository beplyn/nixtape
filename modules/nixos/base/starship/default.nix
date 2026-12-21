{
  config,
  lib,
  pkgs,
  subst,
  ...
}:

let
  # unknown hosts get a generic server icon
  hostIcon =
    {
      chonktop = "󰄛";
      hoststop = "󱀒";
      larptop = "󰞇";
    }
    .${config.networking.hostName} or "󰒋";

  toml = (pkgs.formats.toml { }).generate;

  # one capsule: a blue host head, then a surface bar whose segments are split by a thin
  # separator, so any module can drop out without leaving a gap
  sep = "[](bg:surface fg:muted)";
  open = "[╭─](fg:muted)$hostname$directory";
  close = "[](fg:surface)";
  langs = "$rust$golang$python$nodejs$lua";

  wide = config.programs.starship.settings;

  # 60 to 100 columns: fish-style path, no toolchains, a bare clock
  medium = lib.recursiveUpdate wide
  {
    format = "${open}$git_branch$git_status$nix_shell${close}$fill$cmd_duration$status$time$line_break$character";
    directory = { truncation_length = 3; fish_style_pwd_dir_length = 1; };
    git_branch.truncation_length = 20;
    nix_shell.format = "${sep}[ $symbol]($style)";
    time.format = " [](fg:accent)[ $time ]($style)[](fg:accent)";
  };

  # under 60 columns: one line, the last directory and the branch name
  narrow = lib.recursiveUpdate medium
  {
    format = "$hostname$directory$git_branch${close} $character";
    directory = { truncation_length = 1; fish_style_pwd_dir_length = 0; };
    git_branch.truncation_length = 12;
    character.format = "$symbol ";
    hostname.format = "[](fg:blue)[${hostIcon} ]($style)[](fg:blue bg:surface)";
  };
in

{
  programs.fish.interactiveShellInit = lib.mkAfter (subst
  {
    wide = "100";
    narrow = "60";
    wideConfig = toml "starship.toml" wide;
    mediumConfig = toml "starship-medium.toml" medium;
    narrowConfig = toml "starship-narrow.toml" narrow;
  } (builtins.readFile ./fit.fish));

  programs.starship =
  {
    enable = true;
    interactiveOnly = true;

    settings =
    {
      "$schema" = "https://starship.rs/config-schema.json";
      # the filler line reaches the right edge, so line one always spans the terminal
      format = "${open}$git_branch$git_status$nix_shell${langs}${close}$fill$cmd_duration$status$jobs$time$line_break$character";
      add_newline = true;
      palette = "theme";

      # the shared colour names, so styles read fg:accent, bg:surface
      palettes.theme = config.themes.palette;

      fill =
      {
        symbol = "─";
        style = "fg:surface";
      };

      character =
      {
        format = "[╰─](fg:muted)$symbol ";
        success_symbol = "[❯](bold fg:green)";
        error_symbol = "[❯](bold fg:red)";
        vimcmd_symbol = "[❮](bold fg:accent)";
      };

      hostname =
      {
        format = "[](fg:blue)[ ${hostIcon} ]($style)[](fg:blue bg:surface)";
        ssh_only = false;
        style = "bg:blue fg:background bold";
      };

      directory =
      {
        format = "[ $path]($style)[$read_only]($read_only_style)[ ](bg:surface)";
        style = "bg:surface fg:blue bold";
        read_only_style = "bg:surface fg:red";
        truncation_length = 4;
        truncation_symbol = "…/";
        home_symbol = "";
        read_only = " ";
        substitutions =
        {
          Documents = "󰈙";
          Downloads = " ";
          Music = " ";
          Pictures = " ";
          Projects = "";
        };
      };

      git_branch =
      {
        format = "${sep}[ $symbol $branch ]($style)";
        style = "bg:surface fg:cyan";
        symbol = "";
        truncation_symbol = "…";
      };

      git_status =
      {
        style = "bg:surface fg:red";
        format = "([$all_status$ahead_behind ]($style))";
        up_to_date = "[✔](bg:surface fg:green)";
        untracked = "[󱜺$count](bg:surface fg:yellow)";
        stashed = "[\\$](bg:surface fg:accent)";
        modified = "[$count](bg:surface fg:yellow)";
        renamed = "[󱟀$count](bg:surface fg:accent)";
        deleted = "[$count](bg:surface fg:red)";
        staged = "[$count](bg:surface fg:green)";
        ahead = "[󰜷$count](bg:surface fg:cyan)";
        behind = "[󰜮$count](bg:surface fg:red)";
        diverged = "[󰜷$ahead_count](bg:surface fg:cyan)[󰜮$behind_count](bg:surface fg:red)";
      };

      nix_shell =
      {
        format = "${sep}[ $symbol$state ]($style)";
        symbol = " ";
        style = "bg:surface fg:blue";
      };

      # toolchains, wide terminals only
      rust = { format = "${sep}[ $symbol$version ]($style)"; symbol = " "; style = "bg:surface fg:orange"; };
      golang = { format = "${sep}[ $symbol$version ]($style)"; symbol = " "; style = "bg:surface fg:cyan"; };
      python = { format = "${sep}[ $symbol$version ]($style)"; symbol = " "; style = "bg:surface fg:yellow"; };
      nodejs = { format = "${sep}[ $symbol$version ]($style)"; symbol = " "; style = "bg:surface fg:green"; };
      lua = { format = "${sep}[ $symbol$version ]($style)"; symbol = " "; style = "bg:surface fg:blue"; };

      # right of the filler: one pill each, the clock as an accent tail
      cmd_duration =
      {
        min_time = 1000;
        format = " [](fg:surface)[󰔟 $duration]($style)[](fg:surface)";
        style = "bg:surface fg:yellow";
      };

      status =
      {
        disabled = false;
        format = " [](fg:red)[$symbol$status]($style)[](fg:red)";
        symbol = " ";
        style = "bg:red fg:background bold";
        pipestatus = true;
        pipestatus_format = " [](fg:red)[$symbol$pipestatus]($style)[](fg:red)";
        pipestatus_segment_format = "$status";
        pipestatus_separator = "|";
      };

      jobs =
      {
        format = " [](fg:surface)[$symbol$number]($style)[](fg:surface)";
        symbol = " ";
        style = "bg:surface fg:purple";
      };

      time =
      {
        disabled = false;
        format = " [](fg:accent)[󱑃 $time ]($style)[](fg:accent)";
        style = "bg:accent fg:background bold";
        time_format = "%H:%M";
      };
    };
  };
}
