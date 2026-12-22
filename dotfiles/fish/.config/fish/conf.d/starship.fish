# the prompt: starship, its config from dotfiles/starship (not starship's default ~/.config/starship.toml)
status is-interactive; and command -q starship; or return

set -gx STARSHIP_CONFIG $HOME/.config/starship/starship.toml
starship init fish | source
