# the prompt: starship, its config from dotfiles/starship
status is-interactive; and command -q starship; or return

starship init fish | source

# three prompts by width: 100 columns and up get everything, under 60 a single line
function __starship_fit --on-variable COLUMNS
    set -l dir $HOME/.config/starship
    if test "$COLUMNS" -ge 100
        set -gx STARSHIP_CONFIG $dir/starship.toml
    else if test "$COLUMNS" -ge 60
        set -gx STARSHIP_CONFIG $dir/medium.toml
    else
        set -gx STARSHIP_CONFIG $dir/narrow.toml
    end
end
__starship_fit

# finished prompts collapse to the arrow and the time they ran, so scrollback stays readable
function starship_transient_prompt_func
    set -l code (string replace -rf -- '^--status=' '' $argv)
    test "$code" = 0; and set_color --bold green; or set_color --bold red
    printf '❯ '
    set_color normal
end
function starship_transient_rprompt_func
    set_color brblack
    date +%H:%M
    set_color normal
end
enable_transience
