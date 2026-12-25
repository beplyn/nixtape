# import ~/.config/shell/env.sh (sh syntax) through sh; PATH comes across as a list
set -l env_sh $HOME/.config/shell/env.sh
if test -r $env_sh
    set -l names (string replace -rf '^[^#]*\bexport ([A-Za-z_][A-Za-z0-9_]*)=.*' '$1' < $env_sh)
    for kv in (sh -c '. "$1" >/dev/null 2>&1; env -0' sh $env_sh | string split0)
        set -l parts (string split -m1 = -- $kv)
        contains -- $parts[1] $names; or continue
        if test $parts[1] = PATH
            set -gx PATH (string split : -- $parts[2])
        else
            set -gx $parts[1] $parts[2]
        end
    end
end
