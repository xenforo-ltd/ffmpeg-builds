#!/usr/bin/env bash
# Finds newer upstream releases and updates versions.env. Prints one line for each change.
. "$(dirname "$0")/lib.sh"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

github() { curl -fsSL --retry 3 ${GH_TOKEN:+-H "Authorization: Bearer $GH_TOKEN"} "https://api.github.com/repos/$1"; }
newest() { grep -E '^[0-9]+(\.[0-9]+)+$' | sort -V | tail -1; }

latest() {
	case $1 in
		FFMPEG) curl -fsSL --retry 3 https://ffmpeg.org/releases/ | grep -oE 'ffmpeg-[0-9.]+\.tar\.xz"' | sed 's/^ffmpeg-//; s/\.tar\.xz"$//' | newest ;;
		X264) curl -fsSL --retry 3 https://code.videolan.org/api/v4/projects/videolan%2Fx264/repository/branches/stable | jq -er .commit.id ;;
		LIBVPX) github webmproject/libvpx/tags | jq -r '.[].name' | sed 's/^v//' | newest ;;
		OPUS) github xiph/opus/releases/latest | jq -er .tag_name | sed 's/^v//' ;;
		DAV1D) curl -fsSL --retry 3 'https://code.videolan.org/api/v4/projects/videolan%2Fdav1d/repository/tags' | jq -r '.[].name' | newest ;;
		LAME) curl -fsSL --retry 3 https://sourceforge.net/projects/lame/files/lame/ | grep -oE '/lame/[0-9.]+/' | sed 's#/lame/##; s#/$##' | newest ;;
		ZLIB) github madler/zlib/releases/latest | jq -er .tag_name | sed 's/^v//' ;;
	esac
}

set_value() { sed "s/^$1=.*/$1=$2/" "$root/versions.env" > "$work/env" && cat "$work/env" > "$root/versions.env"; }

changed=0
old_ffmpeg=$FFMPEG_VERSION
for name in $components; do
	variable="${name}_VERSION"
	current=${!variable}
	found=$(latest "$name")
	[ -n "$found" ] || { echo "No version found for $name" >&2; exit 1; }
	if [ "$found" = "$current" ]; then continue; fi
	if [ "$name" != X264 ] && [ "$(printf '%s\n%s\n' "$found" "$current" | sort -V | tail -1)" = "$current" ]; then continue; fi

	printf -v "$variable" %s "$found"
	file="$work/$(source_file "$name")"
	curl -fsSL --retry 3 -o "$file" "$(source_url "$name")"
	if [ "$name" = FFMPEG ]; then
		curl -fsSL --retry 3 -o "$file.asc" "$(source_url FFMPEG).asc"
		mkdir -m 700 "$work/gnupg"
		GNUPGHOME="$work/gnupg" gpg -q --import "$root/ffmpeg-release-key.asc"
		GNUPGHOME="$work/gnupg" gpg -q --verify "$file.asc" "$file"
	fi
	set_value "$variable" "$found"
	set_value "${name}_SHA256" "$(sha256 "$file")"
	echo "- $name: $current to $found"
	changed=1
done
if [ $changed = 1 ]; then
	if [ "$FFMPEG_VERSION" != "$old_ffmpeg" ]; then set_value BUILD_REVISION 1; else set_value BUILD_REVISION $((BUILD_REVISION + 1)); fi
fi
