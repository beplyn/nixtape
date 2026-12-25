{
  subst,
  username,
  ...
}:

{
  security.sudo =
  {
    wheelNeedsPassword = true;
    # only wheel can run the setuid binary
    execWheelOnly = true;
    extraConfig = subst { inherit username; } (builtins.readFile ./sudoers);
  };
}
