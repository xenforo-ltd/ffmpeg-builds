#!/usr/bin/env bash
# musl (Linux) and mingw-w64 (Windows) are linked into the binaries, so the GPL requires their source too.
# Runs while the Docker image is built, and saves the source and Alpine's patches for the installed versions.
set -euo pipefail
out=$1
branch="$(cut -d. -f1,2 /etc/alpine-release)-stable"
mkdir -p "$out"

recipe() {
	mkdir "$out/$2"
	curl -fsSL --retry 3 "https://gitlab.alpinelinux.org/alpine/aports/-/archive/$branch/aports-$branch.tar.gz?path=$1/$2" \
		| tar xz -C "$out/$2" --strip-components=3
	published=$(sed -n 's/^pkgver=//p' "$out/$2/APKBUILD")-r$(sed -n 's/^pkgrel=//p' "$out/$2/APKBUILD")
	installed=$(apk list --installed "$2" 2>/dev/null | sed -n "s/^$2-\([0-9][^ ]*\) .*/\1/p")
	if [ -n "$installed" ] && [ "$installed" != "$published" ]; then
		echo "$2: installed $installed, but the recipe is for $published" >&2
		exit 1
	fi
}

recipe main musl
musl=$(sed -n 's/^pkgver=//p' "$out/musl/APKBUILD")
curl -fsSL --retry 3 -o "$out/musl/musl-$musl.tar.gz" "https://musl.libc.org/releases/musl-$musl.tar.gz"
tar xzf "$out/musl/musl-$musl.tar.gz" -O "musl-$musl/COPYRIGHT" > "$out/LICENSE.musl"

if [ "$(uname -m)" = x86_64 ]; then
	for name in mingw-w64-crt mingw-w64-headers mingw-w64-winpthreads; do recipe community "$name"; done
	mingw=$(sed -n 's/^pkgver=//p' "$out/mingw-w64-crt/APKBUILD")
	curl -fsSL --retry 3 -o "$out/mingw-w64-crt/mingw-w64-v$mingw.tar.bz2" \
		"https://downloads.sourceforge.net/project/mingw-w64/mingw-w64/mingw-w64-release/mingw-w64-v$mingw.tar.bz2"
	tar xjf "$out/mingw-w64-crt/mingw-w64-v$mingw.tar.bz2" -O \
		"mingw-w64-v$mingw/COPYING.MinGW-w64-runtime/COPYING.MinGW-w64-runtime.txt" > "$out/LICENSE.mingw-w64"
fi
