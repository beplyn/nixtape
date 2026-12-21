#!/usr/bin/env bash
# Put the dotfiles in place on any Linux: the programs from Nix (off NixOS: `nix profile`,
# installing Nix first if it's missing), the packages here stowed into ~, the third-party
# assets linked, the theme rendered, the user units enabled. Safe to run again.
#
#   dotfiles/install.sh [--profile desktop|headless] [--no-nix] [--theme <name>] [--dry-run]
#
# Files in the way go to ~/.dotfiles-backup/<time>/, except links into the Nix store, which
# Home Manager left and are dropped. The packages a machine gets: theme/hosts.toml.
set -euo pipefail

repo="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
dotfiles="$repo/dotfiles"
host="$(cat /proc/sys/kernel/hostname 2>/dev/null || hostname)"
host="${host%%.*}"
backup="$HOME/.dotfiles-backup/$(date +%Y%m%d-%H%M%S)"

profile=""
nix_step=1
theme_name=""
dry=0

usage()
{
    sed -n '2,10s/^# \{0,1\}//p' "${BASH_SOURCE[0]}"
}

while [ $# -gt 0 ]
do
    case "$1" in
        --profile) profile="${2:?--profile needs desktop or headless}"; shift 2 ;;
        --no-nix) nix_step=0; shift ;;
        --theme) theme_name="${2:?--theme needs a name}"; shift 2 ;;
        --dry-run) dry=1; shift ;;
        -h|--help) usage; exit 0 ;;
        *) echo "install.sh: unknown argument $1" >&2; usage >&2; exit 2 ;;
    esac
done

say()
{
    printf '\033[1m==>\033[0m %s\n' "$*"
}

run()
{
    if [ "$dry" = 1 ]
    then
        printf '    %s\n' "$*"
    else
        "$@"
    fi
}

is_nixos()
{
    [ -e /etc/NIXOS ]
}

# 1. the programs ---------------------------------------------------------------------------

nix_cmd()
{
    nix --extra-experimental-features 'nix-command flakes' "$@"
}

if [ "$nix_step" = 1 ] && ! is_nixos
then
    if ! command -v nix >/dev/null 2>&1
    then
        if [ -e /nix/var/nix/profiles/default/etc/profile.d/nix-daemon.sh ]
        then
            # shellcheck source=/dev/null
            . /nix/var/nix/profiles/default/etc/profile.d/nix-daemon.sh
        fi
    fi
    if ! command -v nix >/dev/null 2>&1
    then
        say "Nix isn't installed: installing it (multi-user, from nixos.org)"
        read -r -p "    go ahead? [y/N] " yes
        case "$yes" in
            y|Y) ;;
            *) echo "install.sh: no Nix, no programs; rerun with --no-nix to stow only" >&2; exit 1 ;;
        esac
        run sh -c 'curl -fsSL https://nixos.org/nix/install | sh -s -- --daemon --yes'
        # shellcheck source=/dev/null
        . /nix/var/nix/profiles/default/etc/profile.d/nix-daemon.sh
    fi
    if [ -z "$profile" ]
    then
        if [ -n "${WAYLAND_DISPLAY:-}${DISPLAY:-}" ] || [ -d /usr/share/wayland-sessions ] || [ -d /usr/share/xsessions ]
        then
            profile=desktop
        else
            profile=headless
        fi
    fi
    say "programs: nixtape#$profile into your Nix profile"
    # upgrade an earlier install of it rather than adding a second
    if nix_cmd profile list 2>/dev/null | grep -q "packages\.[^.]*\.$profile\$"
    then
        run nix_cmd profile upgrade "$profile"
    else
        run nix_cmd profile add "$repo#$profile"
    fi
    export PATH="$HOME/.nix-profile/bin:$PATH"
fi

for tool in stow python3
do
    if ! command -v "$tool" >/dev/null 2>&1
    then
        echo "install.sh: $tool is missing (it comes with the Nix profile; or install it yourself)" >&2
        exit 1
    fi
done

# 2. which packages ---------------------------------------------------------------------------

mapfile -t packages < <(python3 - "$repo/theme/hosts.toml" "$host" "$dotfiles" <<'EOF'
import os, sys, tomllib
path, host, dotfiles = sys.argv[1:]
table = tomllib.load(open(path, "rb")) if os.path.exists(path) else {}
wanted = table.get(host, {}).get("stow", table.get("default", {}).get("stow", {})).get("packages", ["all"])
have = sorted(d for d in os.listdir(dotfiles) if os.path.isdir(os.path.join(dotfiles, d)) and not d.startswith("."))
for p in (have if wanted == ["all"] else wanted):
    if p in have:
        print(p)
    else:
        print(f"install.sh: no package {p} in dotfiles/", file=sys.stderr)
EOF
)
say "host $host: ${#packages[@]} packages"

# 3. render the templates first, so stow links the rendered files ----------------------------

theme_args=(--no-reload --no-wallpapers)
[ -n "$theme_name" ] && theme_args=("$theme_name" "${theme_args[@]}")
say "rendering the templates"
run python3 "$dotfiles/bin/.local/bin/theme" "${theme_args[@]}"

# 4. clear the way, then stow -----------------------------------------------------------------

# a target is ours if it's a link into dotfiles/; old Home Manager links into the store go,
# anything else is moved to the backup
clear_target()
{
    local target="$1"
    if [ -L "$target" ]
    then
        local dest
        dest="$(readlink "$target")"
        case "$(readlink -f "$target" 2>/dev/null || echo "$dest")" in
            "$dotfiles"/*) return 0 ;;
        esac
        case "$dest" in
            /nix/store/*) run rm "$target"; return 0 ;;
        esac
        # a dangling link (the repo moved, say) holds nothing worth a backup
        if [ ! -e "$target" ]
        then
            run rm "$target"
            return 0
        fi
    elif [ ! -e "$target" ]
    then
        return 0
    elif [ -d "$target" ]
    then
        return 0
    fi
    run mkdir -p "$backup/$(dirname "${target#"$HOME"/}")"
    run mv "$target" "$backup/${target#"$HOME"/}"
    echo "    backed up ~/${target#"$HOME"/}"
}

for pkg in "${packages[@]}"
do
    while IFS= read -r -d '' file
    do
        rel="${file#"$dotfiles/$pkg"/}"
        # parents first, outermost in: a directory Home Manager linked whole (into the
        # read-only store) has to go before anything inside it can be looked at
        parent="$HOME"
        IFS=/ read -r -a parts <<< "$(dirname "$rel")"
        for part in "${parts[@]}"
        do
            [ "$part" = . ] && continue
            parent="$parent/$part"
            if [ -L "$parent" ]
            then
                clear_target "$parent"
            fi
        done
        clear_target "$HOME/$rel"
    done < <(find "$dotfiles/$pkg" -name __pycache__ -prune -o \( -type f -o -type l \) ! -name '*.tmpl' -print0)
done

say "stowing into $HOME"
# --no-folding: real directories in ~, so programs and the assets below never write into the repo
stow_args=(--dir "$dotfiles" --target "$HOME" --no-folding --ignore='\.tmpl$' --ignore='__pycache__' --restow)
[ "$dry" = 1 ] && stow_args+=(--simulate --verbose=1)
stow "${stow_args[@]}" "${packages[@]}"

# 5. third-party assets (packages/assets.nix) ------------------------------------------------

assets=""
for dir in "/etc/profiles/per-user/$USER/share/dotfiles-assets" "$HOME/.nix-profile/share/dotfiles-assets"
do
    if [ -f "$dir/.links" ]
    then
        assets="$dir"
        break
    fi
done
if [ -n "$assets" ]
then
    say "assets from $assets"
    mapfile -t copies < "$assets/.copies"
    while IFS= read -r rel
    do
        [ -n "$rel" ] || continue
        src="$(readlink -f "$assets/$rel")"
        target="$HOME/$rel"
        run mkdir -p "$(dirname "$target")"
        if printf '%s\n' "${copies[@]}" | grep -qxF -- "$rel"
        then
            # a copy (something writes into it): refresh it when the store copy changed
            if [ "$(cat "$target/.dotfiles-asset" 2>/dev/null)" != "$src" ]
            then
                # not one of our copies: keep it in the backup
                if [ -e "$target" ] && [ ! -f "$target/.dotfiles-asset" ]
                then
                    run mkdir -p "$backup/$(dirname "$rel")"
                    run mv "$target" "$backup/$rel"
                    echo "    backed up ~/$rel"
                fi
                run rm -rf "$target"
                run cp -rL --no-preserve=mode "$src" "$target"
                [ "$dry" = 1 ] || printf '%s\n' "$src" > "$target/.dotfiles-asset"
            fi
        else
            if [ -e "$target" ] && [ ! -L "$target" ]
            then
                run mkdir -p "$backup/$(dirname "$rel")"
                run mv "$target" "$backup/$rel"
                echo "    backed up ~/$rel"
            fi
            run ln -sfn "$src" "$target"
        fi
    done < "$assets/.links"
else
    say "no dotfiles-assets in a Nix profile: skipping Sine and Millennium's"
fi

# 5b. yazi's plugins, from its package.toml ---------------------------------------------------

if [ -L "$HOME/.config/yazi/package.toml" ] && command -v ya >/dev/null 2>&1
then
    say "yazi plugins"
    # links left from when Nix provided them: ya can't write into the store
    for link in "$HOME/.config/yazi/plugins"/*.yazi
    do
        [ -L "$link" ] && [[ "$(readlink "$link")" == /nix/store/* ]] && run rm "$link"
    done
    run ya pkg install >/dev/null || echo "    ya pkg install failed (offline?); yazi runs without the plugins"
fi

# 6. what Home Manager did once ---------------------------------------------------------------

say "one-time setup"
run mkdir -p "$HOME/.local/share/calendars/local"

lo="$HOME/.config/libreoffice/4/user/registrymodifications.xcu"
if [ ! -e "$lo" ]
then
    run install -Dm644 "$repo/scripts/dotfiles/libreoffice-defaults.xcu" "$lo"
fi

prism="$HOME/.local/share/PrismLauncher/prismlauncher_update.cfg"
if [ -d "$(dirname "$prism")" ] && command -v crudini >/dev/null 2>&1
then
    run crudini --set "$prism" "" auto_check false
fi

arrpc="$HOME/.config/equibop/sessionData/arrpc-detectable-db.json"
if [ -f "$arrpc" ] && command -v jq >/dev/null 2>&1
then
    run bash "$repo/scripts/dotfiles/patch-detectables.sh" "$arrpc"
fi

if command -v dconf >/dev/null 2>&1 && [ -n "${DBUS_SESSION_BUS_ADDRESS:-}" ]
then
    while IFS='=' read -r key value
    do
        run dconf write "$key" "$value"
    done <<'EOF'
/org/gnome/desktop/interface/color-scheme='prefer-dark'
/org/gnome/desktop/interface/gtk-theme='adw-gtk3'
/org/gnome/desktop/interface/icon-theme='Papirus-Dark'
/org/gnome/desktop/interface/cursor-theme='Bibata-Modern-Classic'
/org/gnome/desktop/interface/cursor-size=24
/org/gnome/desktop/interface/font-name='JetBrainsMono Nerd Font 12'
/org/gnome/desktop/interface/document-font-name='JetBrainsMono Nerd Font 11'
/org/gnome/desktop/interface/monospace-font-name='JetBrainsMono Nerd Font 12'
EOF
fi

# 7. the user units: enable every stowed one that says where it belongs -----------------------

if command -v systemctl >/dev/null 2>&1 && systemctl --user show-environment >/dev/null 2>&1
then
    say "enabling user units"
    run systemctl --user daemon-reload
    units=()
    for pkg in "${packages[@]}"
    do
        for unit in "$dotfiles/$pkg"/.config/systemd/user/*
        do
            [ -f "$unit" ] || continue
            case "$unit" in
                *.tmpl) continue ;;
            esac
            grep -q '^WantedBy=' "$unit" && units+=("$(basename "$unit")")
        done
    done
    [ ${#units[@]} -gt 0 ] && run systemctl --user enable "${units[@]}"
fi

# 8. the theme in full: copies, wallpapers, running programs told ----------------------------

say "theme"
theme_args=()
[ -n "$theme_name" ] && theme_args=("$theme_name")
run python3 "$dotfiles/bin/.local/bin/theme" "${theme_args[@]}"

[ -d "$backup" ] && say "moved files that were in the way to $backup"
say "done"
