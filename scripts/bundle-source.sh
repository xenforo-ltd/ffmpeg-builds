#!/usr/bin/env bash
# Packs the pinned sources with these scripts, to publish beside the builds.
. "$(dirname "$0")/lib.sh"
version=$(release_version)
"$root/scripts/fetch-sources.sh"
name="ffmpeg-$version-source"
stage="$root/work/$name"
rm -rf "$stage"
mkdir -p "$stage/sources"
for component in $components; do cp "$root/sources/$(source_file "$component")" "$stage/sources/"; done
cp -R "$root/scripts" "$root/versions.env" "$root/Dockerfile" "$root/README.md" "$root/.github" "$stage/"
tar czf "$root/dist/$name.tar.gz" -C "$root/work" "$name"
ls -l "$root/dist/$name.tar.gz"
