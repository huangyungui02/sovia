#!/bin/zsh
set -euo pipefail

script_dir=${0:A:h}
output_dir="$script_dir/app-store-previews"
mkdir -p "$output_dir"

font_display="/Library/Fonts/SF-Pro-Display-Semibold.otf"

files=(
  "App Store 1 · One step a day, find your way forward.png"
  "App Store 2 · No rushed answers. See things more clearly.png"
  "App Store 3 · Clear your mind. Find your next step.png"
  "App Store 4 · Turn clarity into action.png"
  "App Store 5 · Understand yourself better over time.png"
  "App Store 6 · Your data. Always in your control.png"
  "App Store 7 · Multiple perspectives, tailored by you.png"
)

headlines=(
  $'One step a day,\nfind your way forward'
  $'No rushed answers.\nSee things more clearly'
  $'Clear your mind.\nFind your next step'
  $'Turn clarity\ninto action'
  $'Understand yourself\nbetter over time'
  $'Your data.\nAlways in your control'
  $'Multiple perspectives,\ntailored by you'
)

backgrounds=(
  '#F6F2EB-#E2ECE7'
  '#F5F1EA-#E6E2F0'
  '#F7F1E8-#E8E0D5'
  '#F4F2ED-#DCE9EA'
  '#F6F0EA-#E9E1EA'
  '#F5F2EC-#E0E8E1'
  '#F5F1EB-#DFE6EF'
)

for index in {1..7}; do
  source_file="$script_dir/${files[$index]}"
  output_file="$output_dir/preview-$index.png"
  work_dir=$(mktemp -d)

  magick -size 1242x2688 "gradient:${backgrounds[$index]}" \
    -fill '#171719' -font "$font_display" -pointsize 80 -gravity north \
    -kerning -1 -interline-spacing 5 -annotate +0+180 "${headlines[$index]}" \
    "$work_dir/base.png"

  magick -size 984x2092 xc:none \
    -fill '#101012' -stroke none \
    -draw 'roundrectangle 2,2 981,2089 120,120' \
    "$work_dir/frame.png"

  magick "$source_file" -resize '944x2052!' "$work_dir/screen-square.png"
  magick -size 944x2052 xc:none -fill white \
    -draw 'roundrectangle 0,0 943,2051 100,100' "$work_dir/mask.png"
  magick "$work_dir/screen-square.png" "$work_dir/mask.png" \
    -alpha off -compose CopyOpacity -composite "$work_dir/screen.png"

  magick "$work_dir/base.png" \
    "$work_dir/frame.png" -geometry +129+520 -compose over -composite \
    "$work_dir/screen.png" -geometry +149+540 -compose over -composite \
    -strip -define png:color-type=2 "$output_file"

  rm -rf "$work_dir"
done

echo "Created 7 previews in $output_dir"
