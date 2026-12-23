#!/usr/bin/env bash
# Runs a built archive through the conversions XenForo makes.
. "$(dirname "$0")/lib.sh"
platform=${1:?platform required}
dir=$(mktemp -d)
trap 'rm -rf "$dir"' EXIT
cd "$dir"
case $platform in
	# Git Bash has no unzip, and its own tar can't read a zip file. The one in Windows can.
	windows-*) "$(cygpath "$SYSTEMROOT")/System32/tar.exe" -xf "$(cygpath -w "$root/dist/ffmpeg-$(release_version)-$platform.zip")" ;;
	*) tar xzf "$root/dist/ffmpeg-$(release_version)-$platform.tar.gz" ;;
esac
ls LICENSE.SOURCE.txt COPYING.GPLv2 COPYING.x264 >/dev/null
# Stops Git Bash rewriting filter expressions that look like paths.
export MSYS_NO_PATHCONV=1
ff() { ./ffmpeg -nostdin -hide_banner -v error -y "$@"; }
expect() {
	got=$(./ffprobe -v error -show_entries stream=codec_name,width,height -of csv=p=0 "$1" | tr -d '\r' | tr '\n' ' ')
	[ "$got" = "$2 " ] || { echo "$1: expected '$2', got '$got'" >&2; exit 1; }
}
banner=$(./ffmpeg -version)
echo "${banner%%$'\n'*}"
encoders=$(./ffmpeg -hide_banner -encoders)
for name in libx264 aac libvpx-vp9 libopus libmp3lame png; do
	grep -qE " $name " <<< "$encoders" || { echo "Missing encoder: $name" >&2; exit 1; }
done
decoders=$(./ffmpeg -hide_banner -decoders)
if grep -qE ' hevc ' <<< "$decoders"; then hevc=1; else hevc=0; fi
[ "$hevc" = "$INCLUDE_HEVC" ] || { echo "INCLUDE_HEVC is $INCLUDE_HEVC, but the build says $hevc" >&2; exit 1; }

ff -f lavfi -i testsrc2=s=640x360:d=1 -f lavfi -i sine=d=1 -c:v libx264 -pix_fmt yuv420p -c:a aac -movflags +faststart -f mp4 a.mp4
expect a.mp4 "h264,640,360 aac"
limits=(-format_whitelist mov,mp4,m4a,3gp,3g2,mj2,matroska,webm -protocol_whitelist file,pipe)
ff "${limits[@]}" -i a.mp4 -vf "scale=trunc(iw*sqrt(57600/(iw*ih))/2)*2:trunc(ih*sqrt(57600/(iw*ih))/2)*2" \
	-c:v libvpx-vp9 -deadline good -cpu-used 4 -c:a libopus -f webm b.webm
expect b.webm "vp9,320,180 opus"
ff "${limits[@]}" -i b.webm -c:v libx264 -c:a aac -ac 2 -f mp4 c.mp4
expect c.mp4 "h264,320,180 aac"
ff -i a.mp4 -vn -c:a libmp3lame -b:a 128k -f mp3 d.mp3
expect d.mp3 "mp3"
ff -i a.mp4 -frames:v 1 -f image2pipe -vcodec png e.png
[ -s e.png ]
echo "$platform: all conversions work"
