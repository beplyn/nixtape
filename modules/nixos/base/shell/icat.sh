# images in the terminal: kitty's protocol in kitty, wezterm's in wezterm
# usage: icat [--kitty | --wezterm] FILE...   (the flag beats detection)

# ask the terminal its name (XTVERSION): ssh drops TERM_PROGRAM, the query gets through
# nearly every terminal answers the DA1 sent after it, which marks the end of the reply
term_name() {
  local fd old reply='' ch da1=$'\e''\[\?[0-9;]*c$'
  { exec {fd}<>/dev/tty; } 2>/dev/null || return 0
  old=$(stty -g <&"$fd") || return 0
  stty -echo -icanon min 0 time 0 <&"$fd"
  printf '\e[>0q\e[c' >&"$fd"
  while IFS= read -r -d '' -n 1 -t 2 -u "$fd" ch; do
    reply+=$ch
    [[ $reply =~ $da1 ]] && break
  done
  stty "$old" <&"$fd"
  exec {fd}>&-
  case $reply in
    *'>|WezTerm'*) echo wezterm ;;
    *'>|kitty'*) echo kitty ;;
  esac
}

proto=
case ${1-} in
  --kitty) proto=kitty; shift ;;
  --wezterm) proto=wezterm; shift ;;
esac

if [ -z "$proto" ]; then
  if [ -n "${KITTY_WINDOW_ID-}" ] || [ "${TERM-}" = xterm-kitty ]; then
    proto=kitty
  elif [ "${TERM_PROGRAM-}" = WezTerm ]; then
    proto=wezterm
  else
    proto=$(term_name)
  fi
  if [ -z "$proto" ]; then
    echo "icat: no image protocol for TERM=${TERM-}, pass --kitty or --wezterm" >&2
    exit 1
  fi
fi

case $proto in
  kitty) exec kitten icat "$@" ;;
  wezterm) exec wezterm imgcat "$@" ;;
esac
