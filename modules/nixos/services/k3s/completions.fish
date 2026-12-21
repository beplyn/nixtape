# k3s's subcommands and flags, asked of the binary itself (urfave/cli's --generate-bash-completion:
# it only prints, and it doesn't unpack k3s's data dir). kubectl, crictl and ctr after `k3s` get
# their own completions; a value with no candidates, such as `--config <TAB>`, gets paths
function __k3s_complete
    set -l tokens (commandline -xpc)
    set -l cur (commandline -ct)

    if set -q tokens[2]; and contains -- $tokens[2] kubectl crictl ctr
        complete -C (string join ' ' -- (string escape -- $tokens[2..]) $cur)
        return
    end

    set -l opts
    if string match -q -- '-*' $cur
        set opts ($tokens $cur --generate-bash-completion 2>/dev/null)
    else
        set opts ($tokens --generate-bash-completion 2>/dev/null)
    end
    # one-letter aliases (h, l) and short flags only repeat the long names
    set opts (string match -rv -- '^(.|-[^-].*)$' $opts)

    if set -q opts[1]
        printf '%s\n' $opts
    else
        __fish_complete_path $cur
    end
end

complete -c k3s -e
complete -c k3s -f -a '(__k3s_complete)'
