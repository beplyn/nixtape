# Ryzen 7 7800X3D + Radeon RX 7900 XTX, 32 GB RAM.
{
  hardware.enableRedistributableFirmware = true;
  hardware.cpu.amd.updateMicrocode = true;

  # 32-bit for Steam
  hardware.graphics =
  {
    enable = true;
    enable32Bit = true;
  };

  # early KMS: full-res Plymouth unlock
  hardware.amdgpu.initrd.enable = true;

  # zram is cheap, so high swappiness
  zramSwap =
  {
    enable = true;
    algorithm = "zstd";
    memoryPercent = 25;
  };
  boot.kernel.sysctl."vm.swappiness" = 180;

  services.fwupd.enable = true;
}
