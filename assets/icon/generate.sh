#!/bin/bash
# Rebuilds every app icon from the SVGs here. Needs Inkscape and ImageMagick.
set -euo pipefail
cd "$(dirname "$0")/../.."
res=android/app/src/main/res
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

for name in background foreground monochrome icon; do
  # A clean environment: Inkscape crashes with the one VS Code's snap sets up.
  env -i HOME="$HOME" PATH=/usr/bin:/bin inkscape "assets/icon/$name.svg" \
    -w 1024 -h 1024 -o "$tmp/$name.png" 2>/dev/null
done

# Android: density, adaptive layer size, plain icon size, corner radius.
while read -r density layer size radius; do
  out=$res/mipmap-$density
  for name in background foreground monochrome; do
    magick "$tmp/$name.png" -resize "${layer}x$layer" -strip \
      "$out/ic_launcher_$name.png"
  done
  magick "$tmp/icon.png" -resize "${size}x$size" \
    \( -size "${size}x$size" xc:black -fill white \
    -draw "roundrectangle 0,0,$((size - 1)),$((size - 1)),$radius,$radius" \) \
    -alpha off -compose CopyOpacity -composite -strip "$out/ic_launcher.png"
done <<'SIZES'
mdpi 108 48 10
hdpi 162 72 16
xhdpi 216 96 21
xxhdpi 324 144 32
xxxhdpi 432 192 42
SIZES

for file in ios/Runner/Assets.xcassets/AppIcon.appiconset/*.png; do
  width=$(identify -format %w "$file")
  magick "$tmp/icon.png" -resize "${width}x$width" -alpha off -strip "$file"
done
