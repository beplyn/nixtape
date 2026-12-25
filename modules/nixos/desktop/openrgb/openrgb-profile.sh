# openrgb-profile NAME: load profile NAME once the server has found the devices.
# --nodetect: only talk to the local server
profile="${1:?usage: openrgb-profile NAME}"

# the server answers before detection finishes; wait for devices
for _ in $(seq 60); do
  if openrgb --nodetect --list-devices 2>/dev/null | grep -q '^[0-9]*: '; then
    exec openrgb --nodetect --profile "$profile"
  fi
  sleep 2
done
echo "openrgb-profile: no devices after 2 minutes" >&2
exit 1
