# delete nix leftovers, old journal logs, temp files, coredumps and stale caches, make the
# current system the boot default, then sum up what was freed
total=0
summary=()

# bytes used on / (the nix store lives there)
used() { df --output=used -B1 / | tail -n 1; }

# a step's freed bytes for the summary, added to the total
row() {
  local n=$2
  if (( n < 0 )); then n=0; fi
  total=$((total + n))
  summary+=("$(printf '%-11s %12s' "$1" "$(numfmt --to=iec-i --suffix=B "$n")")")
}

# what is running now
step() { printf ':: %s\n' "$1"; }

# delete the paths (as root after --sudo), print the bytes they held
drop() {
  local bytes=0 run=()
  if [[ ${1:-} == --sudo ]]; then run=(sudo); shift; fi
  if (( $# == 0 )); then echo 0; return; fi
  bytes=$("${run[@]}" du -sb -- "$@" 2>/dev/null | awk '{ s += $1 } END { print s + 0 }') || true
  "${run[@]}" rm -rf -- "$@" 2>/dev/null || true
  echo "${bytes:-0}"
}

free_before=$(df --output=avail -B1 / | tail -n 1)

step nix
before=$(used)
# every profile's generations past 14 days, then the store; gcroots (dev shells, result links) stay
nh clean all --keep-since 14d --no-gcroots > /dev/null
row nix $((before - $(used)))

# drops the deleted generations from the boot menu
step boot
sudo /run/current-system/bin/switch-to-configuration boot

step journal

jbefore=$(sudo du -sb /var/log/journal 2>/dev/null | cut -f1) || true
sudo journalctl --vacuum-time=14d > /dev/null
jafter=$(sudo du -sb /var/log/journal 2>/dev/null | cut -f1) || true
row journal $(( ${jbefore:-0} - ${jafter:-0} ))

step temp
# everything in /tmp and /var/tmp, any owner or age, but what is in use: open by a
# process (fd or cwd), holding a socket (tmux, X11, kdeconnect) or a service's PrivateTmp
declare -A busy=()
while IFS= read -r p; do
  if [[ -n $p ]]; then busy[$p]=1; fi
done < <(sudo find /proc/[0-9]*/fd /proc/[0-9]*/cwd -maxdepth 1 \( -lname '/tmp/*' -o -lname '/var/tmp/*' \) \
  -printf '%l\n' 2>/dev/null | awk -F/ '$2 == "tmp" { print "/tmp/" $3 } $2 == "var" { print "/var/tmp/" $4 }')
tmp=()
while IFS= read -r -d '' e; do
  [[ -n ${busy[$e]:-} ]] && continue
  [[ -n $(sudo find "$e" -type s -print -quit 2>/dev/null) ]] && continue
  tmp+=("$e")
done < <(sudo find /tmp /var/tmp -mindepth 1 -maxdepth 1 ! -name 'systemd-private-*' \
  ! -name '.X*' ! -name '.*-unix' -print0 2>/dev/null)
row temp "$(drop --sudo "${tmp[@]}")"

step coredumps
mapfile -d '' cores < <(sudo find /var/lib/systemd/coredump -mindepth 1 -maxdepth 1 -print0 2>/dev/null)
row coredumps "$(drop --sudo "${cores[@]}")"

step thumbnails
mapfile -d '' thumbs < <(find "$HOME/.cache/thumbnails" -mindepth 1 -maxdepth 1 -print0 2>/dev/null)
row thumbnails "$(drop "${thumbs[@]}")"

step cache
# cache entries untouched for a month, regenerated on demand
mapfile -d '' cache < <(find "$HOME/.cache" -mindepth 1 -maxdepth 1 -mtime +30 -print0 2>/dev/null)
row cache "$(drop "${cache[@]}")"

free_after=$(df --output=avail -B1 / | tail -n 1)
echo
printf '%-11s %12s\n' step freed
printf '%s\n' "${summary[@]}"
printf '%-11s %12s\n' ----------- ------------
printf '%-11s %12s\n' total "$(numfmt --to=iec-i --suffix=B "$total")"
printf 'free on /: %s -> %s\n' \
  "$(numfmt --to=iec-i --suffix=B "$free_before")" \
  "$(numfmt --to=iec-i --suffix=B "$free_after")"
