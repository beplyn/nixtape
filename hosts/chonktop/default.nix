{ domain, wgKeys, inputs, ... }:

{
  imports = [ ./hardware.nix ];

  networking.hostName = "chonktop";
  boot.kernelPackages = inputs.nix-cachyos-kernel.legacyPackages.x86_64-linux.linuxPackages-cachyos-latest;
  # prebuilt, so nix doesn't compile it
  nix.settings =
  {
    extra-substituters = [ "https://cache.lantian.pub/lantian" ];
    extra-trusted-public-keys = [ "lantian:WVGO7vsRMSEN+h7Lp7kv6SAmrkEXgUGbbXm7jMDjBuQ=" ];
  };
  # hoststop's wg0 peer, at its DDNS name
  wireguard =
  {
    enable = true;
    address = "10.100.0.2/24";
    # NetworkManager profile, toggled from the tray
    networkManager = true;
    peers =
    [
      {
        publicKey = wgKeys.hoststop or "";
        allowedIPs = [ "10.100.0.1/32" ];
        endpoint = "${domain}:51820";
        persistentKeepalive = 25;
      }
    ];
  };
  docker.enable = true;
  qbittorrent.enable = true;
  qbittorrent.openWebUI = false;
  gaming.enable = true;
  llm.enable = true;
  llm.extraModels =
  [
    "qwen3.6:27b-coding"
    # MoE, 23 GB: 64k ctx spills to RAM, but fast
    "qwen3.6:35b-a3b-coding"
  ];
  # 7900 XTX by uuid: the iGPU is in the ROCm list too
  llm.gpu = "GPU-9fac555f6cbbbf7b";
  toolbox.enable = true;
  openrgb.enable = true;
  # hoststop's alerts as notifications
  ntfy.enable = true;

  # 13:00.0 is the iGPU
  displayGpu = "0000:03:00.0";

  # names from hyprctl monitors; the 1080p LG sits left of the Samsung
  monitors =
  [
    {
      name = "HDMI-A-1";
      width = 1920;
      height = 1080;
      refresh = 60.0;
    }
    {
      name = "DP-2";
      width = 2560;
      height = 1440;
      refresh = 200.0;
      primary = true;
    }
  ];

  system.stateVersion = "27.05";
}
