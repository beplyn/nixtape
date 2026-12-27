# ntfy-desktop.sh URL: notify-send for every message of an ntfy topic
# ntfy runs it again as `ntfy-desktop.sh --show` per message, with NTFY_* set
last="$STATE_DIRECTORY/last"

if [ "$1" = --show ]; then
  DBUS_SESSION_BUS_ADDRESS="unix:path=/run/user/$(id -u)/bus"
  export DBUS_SESSION_BUS_ADDRESS
  urgency=normal
  [ "${NTFY_PRIORITY:-3}" != 5 ] || urgency=critical
  # the body is markup
  body="$(printf '%s' "${NTFY_MESSAGE:-}" | sed 's/&/\&amp;/g; s/</\&lt;/g; s/>/\&gt;/g; $!s/$/<br>/')"
  # fails until someone is logged in and the shell is up, so wait for that
  until notify-send -a ntfy -u "$urgency" -- "${NTFY_TITLE:-$NTFY_TOPIC}" "$body" 2>/dev/null; do
    sleep 5
  done
  printf '%s' "$NTFY_ID" > "$last"
  exit
fi

# env, never argv (ps)
NTFY_TOKEN="$(cat "$CREDENTIALS_DIRECTORY/token")"
export NTFY_TOKEN

# what came in while this was off, as far back as the server keeps it (12 hours)
since=()
[ ! -s "$last" ] || since=(--since "$(cat "$last")")
exec ntfy subscribe "${since[@]}" "$1" "$0 --show"
