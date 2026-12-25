{
  config,
  lib,
  pkgs,
  username,
  ...
}:

{
  users.defaultUserShell = pkgs.fish;

  users.users.root.hashedPassword = "!";

  users.users."${username}" =
  {
    isNormalUser = true;
    description = username;
    extraGroups =
    [
      "networkmanager"
      "wheel"
    ]
    ++ lib.optional config.docker.enable "docker";
  };
}
