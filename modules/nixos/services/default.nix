{
  imports =
  [
    ./docker.nix
    ./forgejo-runner.nix
    ./qbittorrent.nix
    ./llm.nix
    ./proxy.nix
    ./k3s
    ./monitoring
    ./pelican
    ./wireguard.nix
  ];
}
