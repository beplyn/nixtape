{
  pkgs,
  headless,
  ...
}:

{
  environment.systemPackages = with pkgs;
  [
    # for vimtutor; `vim` is aliased to nvim
    vim
    git
    # system-wide aliases use it, root too
    eza
  ];

  # ./foo.AppImage via binfmt + appimage-run
  programs.appimage =
  {
    enable = !headless;
    binfmt = true;
  };
}
