# delete nix leftovers, old journals, temp files, coredumps, stale caches, dotfiles backups, old
# trash and logs, make the current system the boot default, then report what was freed
total=0
summary=()

# bytes used on / (holds the store)
used() { df --output=used -B1 / | tail -n 1; }

# print a step's freed bytes and add them to the total
row() {
  local n=$2
  if (( n < 0 )); then n=0; fi
  total=$((total + n))
  printf '   freed %s\n' "$(numfmt --to=iec-i --suffix=B "$n")"
  summary+=("$(printf '%-11s %12s' "$1" "$(numfmt --to=iec-i --suffix=B "$n")")")
}

step() { printf ':: %s\n' "$1"; }

# delete the paths (as root with --sudo), print the bytes they held
drop() {
  local bytes=0 run=()
  if [[ ${1:-} == --sudo ]]; then run=(sudo); shift; fi
  if (( $# == 0 )); then echo 0; return; fi
  bytes=$("${run[@]}" du -sb -- "$@" 2>/dev/null | awk '{ s += $1 } END { print s + 0 }') || true
  "${run[@]}" rm -rf -- "$@" 2>/dev/null || true
  echo "${bytes:-0}"
}

# nix-store --gc's output as one live line (a counter and the newest path), then its summary
gc_progress() {
  local tty=0
  if [[ -t 1 ]]; then tty=1; fi
  awk -v tty="$tty" '
    function clear() { if (tty) printf "\r\033[K" }
    /^deleting .\/nix\/store\// {
      n++
      if (tty) { sub(/^.*\/[a-z0-9]+-/, ""); sub(/.$/, ""); printf "\r\033[K   %d deleted: %.50s", n, $0; fflush() }
      next
    }
    /^finding garbage/ { print "   finding what is still used"; fflush(); next }
    /^deleting unused links/ { clear(); print "   " n + 0 " paths deleted, now checking deduplicated files (minutes on a big store)"; fflush(); next }
    /^deleting garbage/ || /hard linking is/ || /store paths deleted/ { next }
    { clear(); print "   " $0; fflush() }
  '
}

free_before=$(df --output=avail -B1 / | tail -n 1)

step nix
before=$(used)
# generations older than 7 days, then the store; gcroots (dev shells, results) stay
nh clean all --keep-since 7d --no-gcroots --no-gc | sed -u 's/\x1b\[[0-9;]*m//g' \
  | awk '/^- DEL/ { print "   old generation " $3; n++ } END { if (!n) print "   no old generations" }'
nix-store --gc 2>&1 | gc_progress
row nix $((before - $(used)))

# drop deleted generations from the boot menu
step boot
sudo /run/current-system/bin/switch-to-configuration boot

step journal

jbefore=$(sudo du -sb /var/log/journal 2>/dev/null | cut -f1) || true
sudo journalctl --vacuum-time=7d > /dev/null
jafter=$(sudo du -sb /var/log/journal 2>/dev/null | cut -f1) || true
row journal $(( ${jbefore:-0} - ${jafter:-0} ))

step temp
# all of /tmp and /var/tmp except what's in use: changed in the last 24 hours (programs
# don't keep every file open), open by a process (fd or cwd), a running process's TMPDIR,
# a socket (tmux, X11, kdeconnect) or a service's PrivateTmp
declare -A busy=()
while IFS= read -r p; do
  if [[ -n $p ]]; then busy[$p]=1; fi
done < <(
  {
    # || true: processes end meanwhile, and an error here would skip the rest
    sudo find /proc/[0-9]*/fd /proc/[0-9]*/cwd -maxdepth 1 \( -lname '/tmp/*' -o -lname '/var/tmp/*' \) \
      -printf '%l\n' 2>/dev/null || true
    sudo sh -c 'cat /proc/[0-9]*/environ 2>/dev/null' | tr '\0' '\n' | sed -n 's/^TMPDIR=//p' || true
  } | awk -F/ '$2 == "tmp" { print "/tmp/" $3 } $2 == "var" { print "/var/tmp/" $4 }'
)
# Claude Code opens its files only briefly: keep its folders while any session runs
claude=false
if pgrep -f '(^|/)claude( |$)' > /dev/null; then claude=true; fi
tmp=()
while IFS= read -r -d '' e; do
  [[ -n ${busy[$e]:-} ]] && continue
  if $claude && [[ ${e##*/} == claude-* ]]; then continue; fi
  [[ -n $(sudo find "$e" \( -type s -o -cmin -1440 \) -print -quit 2>/dev/null) ]] && continue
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
# entries with nothing in them changed for 7 days (a folder's own date misses deeper
# changes); wallpapers holds the current one
cache=()
while IFS= read -r -d '' e; do
  [[ -n $(find "$e" ! -mtime +7 -print -quit 2>/dev/null) ]] && continue
  cache+=("$e")
done < <(find "$HOME/.cache" -mindepth 1 -maxdepth 1 -mtime +7 ! -name wallpapers -print0 2>/dev/null)
row cache "$(drop "${cache[@]}")"

step dotfiles
# what install.sh moved out of the way, older than 7 days
mapfile -d '' backups < <(find "$HOME/.dotfiles-backup" -mindepth 1 -maxdepth 1 -type d \
  -name '[0-9]*-[0-9]*' -mtime +7 -print0 2>/dev/null)
row dotfiles "$(drop "${backups[@]}")"

step trash
# trashed over 7 days ago; the .trashinfo is written at that moment
trash="$HOME/.local/share/Trash"
old=()
while IFS= read -r -d '' i; do
  n=${i##*/}
  old+=("$trash/files/${n%.trashinfo}" "$i")
done < <(find "$trash/info" -maxdepth 1 -name '?*.trashinfo' -mtime +7 -print0 2>/dev/null)
row trash "$(drop "${old[@]}")"

step logs
# programs' own logs, not written to for 7 days
mapfile -d '' logs < <(find "$HOME/.local/state" -type f -name '*.log' -mtime +7 -print0 2>/dev/null)
row logs "$(drop "${logs[@]}")"

step npm
# downloads only, npm fetches them again
npm=()
if [[ -d $HOME/.npm/_cacache ]]; then npm=("$HOME/.npm/_cacache"); fi
row npm "$(drop "${npm[@]}")"

if command -v docker > /dev/null; then
  step docker
  # untagged images left by rebuilds and pulls; tagged ones, containers and volumes stay
  before=$(used)
  docker image prune -f > /dev/null 2>&1 || true
  row docker $((before - $(used)))
fi

free_after=$(df --output=avail -B1 / | tail -n 1)
echo
printf '%-11s %12s\n' step freed
printf '%s\n' "${summary[@]}"
printf '%-11s %12s\n' ----------- ------------
printf '%-11s %12s\n' total "$(numfmt --to=iec-i --suffix=B "$total")"
printf 'free on /: %s -> %s\n' \
  "$(numfmt --to=iec-i --suffix=B "$free_before")" \
  "$(numfmt --to=iec-i --suffix=B "$free_after")"
