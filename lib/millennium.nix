final: prev:
let
  millennium = final.millennium;
in
{
  millennium-steam = prev.steam.override
  {
    extraLibraries = pkgs: [
      millennium
      pkgs.pkgsi686Linux.openssl
      pkgs.openssl
    ];
    extraEnv = {
      MILLENNIUM_RUNTIME_PATH = "${millennium}/lib/libmillennium_x86.so";
      MILLENNIUM_RUNTIME_PATH_X64 = "${millennium}/lib/libmillennium_x64.so";
    };
    extraProfile = ''
      ln -sf ${millennium}/lib/libmillennium_bootstrap_x86.so "$HOME/.local/share/Steam/ubuntu12_32/libXtst.so.6"
      ln -sf ${millennium}/lib/libmillennium_bootstrap_hhx64.so "$HOME/.local/share/Steam/ubuntu12_64/libXtst.so.6"
      mkdir -p "$HOME/.local/share/Steam/steamrt64"
      ln -sf ${millennium}/lib/libmillennium_bootstrap_x64.so "$HOME/.local/share/Steam/steamrt64/libXtst.so.6"
    '';
  };
}
