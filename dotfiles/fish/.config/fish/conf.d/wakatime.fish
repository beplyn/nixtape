# shell time to Wakapi (docs/wakapi.md): each command is a heartbeat, its program the entity,
# the git repo it ran in the project
status is-interactive; or exit
command -q wakatime-cli; and test -r ~/.config/wakatime/api-key; or exit

function __wakatime_heartbeat --on-event fish_postexec
    set -l program (string split -f1 ' ' -- (string trim -- $argv[1]))
    test -n "$program"; or return
    set -l args --write --plugin fish-wakatime/1.0 --entity-type app --entity $program
    set -l root (command git rev-parse --show-toplevel 2>/dev/null)
    and set -a args --project (path basename $root)
    command wakatime-cli $args &>/dev/null &
    disown 2>/dev/null
end
