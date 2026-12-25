# shellcheck shell=bash
# shared by rebuild and keys: messages, error trap, hidden input

# glyphs: info, warning, error, secret, prompts
info() { printf '\e[34m\e[0m %s\n' "$*"; }
warn() { printf '\e[33m\e[0m %s\n' "$*" >&2; }
err() { printf '\e[31m\e[0m %s\n' "$*" >&2; }
upload() { printf '\e[36m\e[0m %s\n' "$*"; }
key=$'\e[35m'""$'\e[0m'

# a failed command (also in functions) names itself and its line, then stops
set -E
trap 'err "stopped at line $LINENO: $BASH_COMMAND (fix it and run ${0##*/} again)"' ERR
trap 'err "stopped by you"; exit 130' INT

if [ "$(id -un)" != "@username@" ]; then
  err "run ${0##*/} as @username@, not $(id -un)"
  exit 1
fi

# per-host identities in ~/.ssh and gpg, never the repo
uid="@username@ (@hostName@) <@email@>"
sshKey="$HOME/.ssh/id_ed25519"

# read_hidden VAR PROMPT: read -s echoing *; backspace works
read_hidden() {
  local -n into="$1"
  local ch
  into=
  printf '%s' "$2" >&2
  while IFS= read -rsn1 ch; do
    case "$ch" in
      '') break ;;
      $'\x7f' | $'\b')
        if [ -n "$into" ]; then
          into="${into%?}"
          printf '\b \b' >&2
        fi
        ;;
      *)
        into+="$ch"
        printf '*' >&2
        ;;
    esac
  done
  echo >&2
}
