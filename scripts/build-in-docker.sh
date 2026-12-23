#!/usr/bin/env bash
# Builds linux-x86_64, linux-aarch64 or windows-x86_64 in Docker.
. "$(dirname "$0")/lib.sh"
platform=${1:?platform required}
arch=$([ "$platform" = linux-aarch64 ] && echo arm64 || echo amd64)
"$root/scripts/fetch-sources.sh"
docker build --platform "linux/$arch" -t "xf-ffmpeg-build:$arch" "$root"
docker run --rm --platform "linux/$arch" -e JOBS="${JOBS:-}" -u "$(id -u):$(id -g)" -v "$root:/build" \
	"xf-ffmpeg-build:$arch" bash /build/scripts/build.sh "$platform"
if [ "$platform" = windows-x86_64 ]; then
	# This image has the source of both toolchains, for bundle-source.sh.
	docker run --rm --platform "linux/$arch" -u "$(id -u):$(id -g)" -v "$root/dist:/dist" "xf-ffmpeg-build:$arch" \
		tar czf /dist/toolchain-sources.tar.gz -C / toolchain-sources
fi
