#!/usr/bin/env bash
# Writes dist/manifest.json for the archives in dist/. All five platforms must be there.
. "$(dirname "$0")/lib.sh"
version=$(release_version)
base="https://downloads.xenforo.com/ffmpeg/$version"
builds='{}'
for platform in linux-x86_64 linux-aarch64 darwin-arm64 darwin-x86_64 windows-x86_64; do
	case $platform in windows-*) extension=zip ;; *) extension=tar.gz ;; esac
	file="ffmpeg-$version-$platform.$extension"
	path="$root/dist/$file"
	builds=$(jq --arg platform "$platform" --arg url "$base/$file" --arg sha256 "$(sha256 "$path")" \
		--argjson size "$(wc -c < "$path")" '.[$platform] = {url: $url, sha256: $sha256, size: $size}' <<< "$builds")
done
[ -f "$root/dist/ffmpeg-$version-source.tar.gz" ]
jq -n --arg version "$version" --arg released "$(date -u +%Y-%m-%dT%H:%M:%SZ)" \
	--arg source "$base/ffmpeg-$version-source.tar.gz" --argjson builds "$builds" \
	'{version: $version, released_at: $released, license: "GPL-2.0-or-later", source_url: $source, builds: $builds}' \
	> "$root/dist/manifest.json"
