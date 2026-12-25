# GRUB theme assets in $out; @name@ from grub-theme.nix
# GRUB only reads 8-bit RGB(A) PNGs: slices and icons are forced to PNG32
set -eu
# $'\uXXXX' needs a UTF-8 locale
export LC_ALL=C.UTF-8
mkdir -p "$out/icons"
cd "$out"

regular="@fontRegular@"
bold="@fontBold@"

# ascii, latin-1, arrows, bullets: the full font takes seconds to load
range=0x20-0x7E,0xA0-0xFF,0x2190-0x21FF,0x2022-0x2022
grub-mkfont -n JetBrains -s @px24@ -r "$range" -o font-24.pf2 "$regular"
grub-mkfont -n JetBrains -s @px28@ -r "$range" -o font-28.pf2 "$regular"
grub-mkfont -n JetBrains -s @px28@ -r "$range" -o font-bold-28.pf2 "$bold"
grub-mkfont -n JetBrains -s @px60@ -r "$range" -o font-bold-60.pf2 "$bold"

# slice <file> <name> <size> <corner>: cut a square into GRUB's nine box parts
slice() {
  local f=$1 name=$2 s=$3 c=$4
  local m=$((s - 2 * c)) far=$((s - c))
  magick "$f" -crop "${c}x${c}+0+0" +repage "PNG32:${name}_nw.png"
  magick "$f" -crop "${m}x${c}+${c}+0" +repage "PNG32:${name}_n.png"
  magick "$f" -crop "${c}x${c}+${far}+0" +repage "PNG32:${name}_ne.png"
  magick "$f" -crop "${c}x${m}+0+${c}" +repage "PNG32:${name}_w.png"
  magick "$f" -crop "${m}x${m}+${c}+${c}" +repage "PNG32:${name}_c.png"
  magick "$f" -crop "${c}x${m}+${far}+${c}" +repage "PNG32:${name}_e.png"
  magick "$f" -crop "${c}x${c}+0+${far}" +repage "PNG32:${name}_sw.png"
  magick "$f" -crop "${m}x${c}+${c}+${far}" +repage "PNG32:${name}_s.png"
  magick "$f" -crop "${c}x${c}+${far}+${far}" +repage "PNG32:${name}_se.png"
  rm "$f"
}

# box name size radius fill stroke strokewidth corner: sliced rounded rect
box() {
  local name=$1 s=$2 r=$3 fill=$4 stroke=$5 w=$6 c=$7
  local lo=$((w / 2)) hi=$((s - 1 - w / 2))
  magick -size "${s}x${s}" xc:none -fill "$fill" -stroke "$stroke" -strokewidth "$w" \
    -draw "roundrectangle $lo,$lo $hi,$hi $r,$r" box.png
  slice box.png "$name" "$s" "$c"
}

# pill <name> <colour>: thin bar centred in GRUB's 28px row
pill() {
  magick -size @px28@x@px28@ xc:none -fill "$2" -draw "roundrectangle 0,@px10@ $((@px28@ - 1)),@px17@ @px4@,@px4@" pill.png
  slice pill.png "$1" @px28@ @px10@
}

box panel @px96@ @px12@ "@mantle@e6" "@accent@59" 2 @px12@
# selected entry solid accent; others rounded rows of the card's mantle
box select @px56@ @px10@ "@accent@66" "@accent@" 2 @px10@
box item @px56@ @px10@ "@mantle@d9" "@surface@" 2 @px10@
pill track "@surface@"
pill fill "@accent@"
box thumb @px12@ @px4@ "@muted@" none 0 @px4@

# wallpaper cover-cropped, darker toward the bottom
magick "@bootImage@" -resize @width@x@height@^ -gravity center -extent @width@x@height@ bg.png
magick -size @width@x@height@ gradient:"rgba(0,0,0,0.25)"-"rgba(0,0,0,0.7)" scrim.png
magick bg.png scrim.png -composite grid.png
rm scrim.png
# glass column: blurred, tinted wallpaper, as on the LUKS screen
magick grid.png \( grid.png -blur 0x$((40 * @height@ / 1440)) \
  -crop $((@width@ * 46 / 100))x@height@+0+0 +repage -fill "@background@" -colorize 45 \) \
  -composite grid.png
# rainbow foot, one colour per accent
stripe=()
for c in "@red@" "@orange@" "@yellow@" "@green@" "@cyan@" "@blue@" "@purple@"; do
  stripe+=(xc:"$c")
done
magick -size 275x5 "${stripe[@]}" +append -resize '@width@x5!' stripe.png
magick grid.png \
  stripe.png -geometry +0+$((@height@ - 5)) -composite \
  png24:background.png
rm bg.png grid.png stripe.png

# icon class glyph colour: glyph trimmed and centred in the icon box
icon() {
  magick -background none -fill "$3" -font "$regular" -pointsize 96 label:"$2" \
    -trim +repage -resize @px30@x@px30@ -gravity center -extent @px36@x@px36@ "PNG32:icons/$1.png"
}
icon nixos      $'' "@ic_nixos@"
icon submenu    $'' "@ic_submenu@"
icon efi        $'' "@ic_efi@"
icon windows    $'' "@ic_windows@"
icon gnu-linux  $'' "@ic_gnu_linux@"
icon linux      $'' "@ic_linux@"
icon os         $'' "@ic_os@"
icon arch       $'' "@ic_arch@"
icon debian     $'' "@ic_debian@"
icon ubuntu     $'' "@ic_ubuntu@"
icon fedora     $'' "@ic_fedora@"
icon manjaro    $'' "@ic_manjaro@"
icon opensuse   $'' "@ic_opensuse@"
icon gentoo     $'' "@ic_gentoo@"
icon macosx     $'' "@ic_macosx@"

cp "@themeTxt@" theme.txt
