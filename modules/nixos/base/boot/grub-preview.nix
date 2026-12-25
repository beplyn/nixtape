# `grub-preview`: the boot menu in a window, with this host's theme
{
  pkgs,
  subst,
  theme,
  screen,
}:

pkgs.writeShellApplication
{
  name = "grub-preview";
  runtimeInputs = with pkgs;
  [
    coreutils
    grub2_efi
    mtools
    qemu
    xorriso
  ];
  text = subst
  {
    theme = "${theme}";
    width = toString screen.width;
    height = toString screen.height;
    ovmf = "${pkgs.OVMF.fd}/FV/OVMF.fd";
  }
  (builtins.readFile ./grub-preview.sh);
}
