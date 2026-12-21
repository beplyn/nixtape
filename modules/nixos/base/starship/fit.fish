# three prompts by width: @wide@ columns and up get everything, under @narrow@ a single line
function __starship_fit --on-variable COLUMNS
    if test "$COLUMNS" -ge @wide@
        set -gx STARSHIP_CONFIG @wideConfig@
    else if test "$COLUMNS" -ge @narrow@
        set -gx STARSHIP_CONFIG @mediumConfig@
    else
        set -gx STARSHIP_CONFIG @narrowConfig@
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
