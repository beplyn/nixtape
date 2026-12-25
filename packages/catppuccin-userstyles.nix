# Catppuccin's userstyles compiled in the theme's palette, for Stylus; `theme` calls it
# (docs/dotfiles.md). The styles are the catppuccin-userstyles input, LESS is nixpkgs' lessc.
{ inputs, pkgs }:

pkgs.runCommand "catppuccin-userstyles" { } ''
  less=${pkgs.lessc}/lib/lessc/packages/less
  if [ ! -f "$less/package.json" ]; then
    echo "catppuccin-userstyles: lessc no longer has its less module at $less" >&2
    exit 1
  fi
  mkdir -p $out/bin
  cat > $out/bin/catppuccin-userstyles <<EOF
  #!${pkgs.runtimeShell}
  export LESS_MODULE=$less USERSTYLES=${inputs.catppuccin-userstyles}
  exec ${pkgs.nodejs}/bin/node ${./catppuccin-userstyles.mjs} "\$@"
  EOF
  chmod +x $out/bin/catppuccin-userstyles
''
