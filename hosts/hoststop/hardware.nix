# Intel Arc, wired NICs.
{ pkgs, ... }:

{
  # no graphics stack: iHD and oneVPL (VA-API, QSV), compute-runtime (OpenCL)
  hardware.enableRedistributableFirmware = true;
  hardware.graphics =
  {
    enable = true;
    extraPackages = with pkgs;
    [
      intel-media-driver
      vpl-gpu-rt
      intel-compute-runtime
    ];
  };
  environment.sessionVariables.LIBVA_DRIVER_NAME = "iHD";
  hardware.intel-gpu-tools.enable = true;

  # WoL on every wired NIC (enable it in the BIOS too)
  services.udev.extraRules = ''
    ACTION=="add", SUBSYSTEM=="net", KERNEL=="en*", RUN+="${pkgs.ethtool}/bin/ethtool -s $name wol g"
  '';
  # stop NetworkManager resetting it (64 = magic)
  networking.networkmanager.settings.connection."ethernet.wake-on-lan" = 64;
}
