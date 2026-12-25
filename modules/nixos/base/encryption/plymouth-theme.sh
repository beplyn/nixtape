# Plymouth theme images in $dir; @name@ from plymouth-theme.nix
# drawn for 2560x1440; unlock.script scales them
set -eu
export LC_ALL=C.UTF-8
dir="$out/share/plymouth/themes/palette"
mkdir -p "$dir"
cd "$dir"

# wallpaper cover-cropped, darker toward the bottom
magick "@bootImage@" -resize 2560x1440^ -gravity center -extent 2560x1440 \
  \( -size 2560x1440 gradient:"rgba(0,0,0,0.25)"-"rgba(0,0,0,0.7)" \) -composite background.png

# glass column: blurred, tinted wallpaper
magick "@bootImage@" -resize 2560x1440^ -gravity center -extent 2560x1440 -blur 0x40 \
  -crop 1178x1440+0+0 +repage -fill "@background@" -colorize 45 glass.png

# fixed text drawn here so it matches the greeter
regular="@fontRegular@"
bold="@fontBold@"
magick -background none -font "$bold" -pointsize 132 -fill "@accent@" \
  label:"@host@" -trim +repage PNG32:title.png
magick -background none -font "$regular" -pointsize 18 -fill "@subtext@" \
  label:"encrypted disk" -trim +repage PNG32:subtitle.png

# palette NixOS logo, trimmed, and its ring
magick "@logo@/logo.png" -trim +repage -resize 112x112 PNG32:logo.png
magick -size 176x176 xc:none -fill none -stroke "@accent@" -strokewidth 3 \
  -draw "circle 88,88 88,4" PNG32:ring.png

# a dot per palette colour, for spinner and passphrase
i=0
for c in "@red@" "@orange@" "@yellow@" "@green@" "@cyan@" "@blue@" "@purple@"; do
  magick -size 16x16 xc:none -fill "$c" -draw "circle 8,8 8,2" "PNG32:dot-$i.png"
  i=$((i + 1))
done

# card and passphrase field, as in the greeter
magick -size 400x220 xc:none -fill "@mantle@e6" -stroke "@accent@66" -strokewidth 2 \
  -draw "roundrectangle 1,1 398,218 16,16" PNG32:card.png
magick -size 336x60 xc:none -fill "@background@" -stroke "@surface@" -strokewidth 2 \
  -draw "roundrectangle 1,1 334,58 14,14" PNG32:box.png
# red-edged field for a wrong passphrase
magick -size 336x60 xc:none -fill "@background@" -stroke "@red@" -strokewidth 2 \
  -draw "roundrectangle 1,1 334,58 14,14" PNG32:box-error.png
# tries left: filled dot per remaining, hollow per used
magick -size 14x14 xc:none -fill "@accent@" -draw "circle 7,7 7,1" PNG32:try-on.png
magick -size 14x14 xc:none -fill "@surface@" -draw "circle 7,7 7,1" PNG32:try-off.png
# unlock wipe band, scaled by unlock.script
magick \( -size 128x256 gradient:"@accent@-@accent@00" -rotate 90 \) \
  \( -size 128x256 gradient:"@accent@00-@accent@" -rotate 90 \) +append PNG32:wipe.png

cp "@script@" palette.script
cat > palette.plymouth <<EOF
[Plymouth Theme]
Name=palette
Description=Palette-built unlock screen
ModuleName=script

[script]
ImageDir=$dir
ScriptFile=$dir/palette.script
EOF
