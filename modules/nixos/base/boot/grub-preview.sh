# grub-preview: the boot menu in QEMU, themed as the last rebuild built it. Dummy entries,
# nothing boots. @width@x@height@ from grub-preview.nix.
set -eu
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT

iso="$work/iso"
mkdir -p "$iso/boot/grub/themes/rice"
cp -r "@theme@"/. "$iso/boot/grub/themes/rice/"
chmod -R u+w "$iso"

cat > "$iso/boot/grub/grub.cfg" <<'EOF'
set timeout=-1
set default=0
insmod all_video
insmod gfxterm
insmod png
set gfxmode=@width@x@height@,auto
set gfxpayload=keep
terminal_output gfxterm
set theme=/boot/grub/themes/rice/theme.txt
export theme
EOF

# theme fonts, loaded as the real config does; otherwise GRUB's 16px font
for f in "$iso/boot/grub/themes/rice"/*.pf2; do
  echo "loadfont /boot/grub/themes/rice/$(basename "$f")" >> "$iso/boot/grub/grub.cfg"
done

cat >> "$iso/boot/grub/grub.cfg" <<'EOF'

menuentry "NixOS" --class nixos { echo "preview: not booting"; sleep 2 }
menuentry "previous generations" --class submenu { echo "preview: not booting"; sleep 2 }
menuentry "UEFI Firmware Settings" --class efi { echo "preview: not booting"; sleep 2 }
menuentry "Windows Boot Manager" --class windows { echo "preview: not booting"; sleep 2 }
EOF

grub-mkrescue -o "$work/preview.iso" "$iso" >/dev/null 2>&1

# OVMF, as the real boot is EFI
accel=tcg
if [ -w /dev/kvm ]; then accel=kvm; fi
qemu-system-x86_64 \
  -accel "$accel" \
  -machine q35 \
  -m 1024 \
  -bios "@ovmf@" \
  -vga none \
  -device "VGA,vgamem_mb=32,xres=@width@,yres=@height@" \
  -cdrom "$work/preview.iso" \
  -display "${GRUB_PREVIEW_DISPLAY:-gtk}" \
  -no-reboot
