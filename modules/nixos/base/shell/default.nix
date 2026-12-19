{
  lib,
  pkgs,
  themes,
  headless,
  ...
}:

let
  # kitten or wezterm, whichever the terminal provides on PATH
  icat = pkgs.writeShellApplication
  {
    name = "icat";
    text = builtins.readFile ./icat.sh;
  };
  garbageCollect = pkgs.writeShellApplication
  {
    name = "garbage-collect";
    runtimeInputs = [ pkgs.nh ];
    text = builtins.readFile ./garbage-collect.sh;
  };
in
{
  # a folder's .envrc (`use flake`) loads its dev shell on cd; nix-direnv caches it
  programs.direnv =
  {
    enable = true;
    nix-direnv.enable = true;
    silent = true;
  };

  programs.fish =
  {
    enable = true;
    shellAbbrs =
    {
      g = "git";
      tree = "eza --icons --tree --color=auto";
      trel = "eza --icons --tree -a -I \".git\" --color=auto --level=2";
      gc = "garbage-collect";
      ll = "eza -la --icons";
      flu = "nix flake update && git add . && git commit -m \"flake update\"";
      ".." = "cd ..";
      "..." = "cd ../..";
    }
    # one per theme: `rose-pine` -> rebuild rose-pine
    // lib.genAttrs themes (t: "rebuild ${t}");
    shellAliases =
    {
      y = "yazi";
      lg = "lazygit";
      repo-update = "git fetch && git pull --rebase && git push";
      v = if headless then "vim" else "nvim";
      ls = "eza";
      grp = "rg --color=auto";
    };
    generateCompletions = true;

    # fish overrides the inherited EDITOR (nano, from before the rebuild)
    shellInit = ''
      set -gx GPG_TTY (tty)
      set -gx EDITOR ${if headless then "vim" else "nvim"}
      set -gx VISUAL $EDITOR
    '';
    interactiveShellInit = builtins.readFile ./init.fish;
  };
  environment.systemPackages = [ icat garbageCollect ];

  # system-wide, fish skips the home session vars; beats nano's mkDefault
  environment.variables =
  {
    EDITOR = if headless then "vim" else "nvim";
    VISUAL = if headless then "vim" else "nvim";
  };

  programs.zoxide =
  {
    enable = true;
    enableFishIntegration = true;
  };

  # typo fixes: closest match, `f` for the last command, ctrl-x ctrl-x for this one
  programs.pay-respects =
  {
    enable = true;
    alias = "f";
  };
}
