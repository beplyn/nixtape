# interactive bash: the same starship prompt as fish (dotfiles/starship)
[[ $- == *i* ]] || return

if command -v starship >/dev/null 2>&1; then
    export STARSHIP_CONFIG="$HOME/.config/starship/starship.toml"
    eval "$(starship init bash)"
fi
