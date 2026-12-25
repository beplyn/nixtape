# images in the terminal: kitty's protocol in kitty, wezterm's in wezterm
# usage: icat [--kitty | --wezterm] FILE...   (the flag beats detection)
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
    echo "icat: no image protocol for TERM=${TERM-}, pass --kitty or --wezterm" >&2
    exit 1
  fi
fi

case $proto in
  kitty) exec kitten icat "$@" ;;
  wezterm) exec wezterm imgcat "$@" ;;
esac
