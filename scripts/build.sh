#!/usr/bin/env bash
# Builds one platform: linux-x86_64, linux-aarch64, windows-x86_64, darwin-arm64 or darwin-x86_64.
# Linux and Windows builds run in the Dockerfile's Alpine image (see build-in-docker.sh).
. "$(dirname "$0")/lib.sh"
platform=${1:?platform required}
version=$(release_version)
work="$root/work/$platform"
prefix="$work/prefix"
jobs=${JOBS:-$(getconf _NPROCESSORS_ONLN)}
exe=
cross=
host=()
meson_args=()
ffmpeg_args=()
ldflags=
cflags="-O2 -fstack-protector-strong"

case $platform in
	linux-x86_64 | linux-aarch64)
		vpx_target=$([ "$platform" = linux-x86_64 ] && echo x86_64-linux-gcc || echo arm64-linux-gcc)
		ldflags="-static -Wl,-z,stack-size=2097152"
		;;
	windows-x86_64)
		exe=.exe
		cross=x86_64-w64-mingw32-
		vpx_target=x86_64-win64-gcc
		host=(--host=x86_64-w64-mingw32)
		ldflags=-static
		meson_args=(--cross-file "$work/mingw.txt")
		ffmpeg_args=(--arch=x86_64 --target-os=mingw32 --cross-prefix=$cross --enable-cross-compile)
		;;
	darwin-arm64 | darwin-x86_64)
		export MACOSX_DEPLOYMENT_TARGET=11.0
		vpx_target=$([ "$platform" = darwin-arm64 ] && echo arm64-darwin20-gcc || echo x86_64-darwin20-gcc)
		;;
	*)
		echo "Unknown platform: $platform" >&2
		exit 1
		;;
esac

"$root/scripts/fetch-sources.sh"
rm -rf "$work"
mkdir -p "$prefix" "$root/dist"
for name in $components; do
	dir="$work/$(echo "$name" | tr '[:upper:]' '[:lower:]')"
	mkdir "$dir"
	tar xf "$root/sources/$(source_file "$name")" -C "$dir" --strip-components=1
done
export PKG_CONFIG_LIBDIR="$prefix/lib/pkgconfig"
export CFLAGS="$cflags"

cd "$work/zlib"
if [ -n "$cross" ]; then
	make -f win32/Makefile.gcc -j"$jobs" PREFIX=$cross libz.a
	make -f win32/Makefile.gcc PREFIX=$cross install SHARED_MODE=0 \
		INCLUDE_PATH="$prefix/include" LIBRARY_PATH="$prefix/lib" BINARY_PATH="$prefix/bin"
else
	./configure --static --prefix="$prefix"
	make -j"$jobs" libz.a
	make install
fi

cd "$work/x264"
./configure --prefix="$prefix" --enable-static --enable-pic --disable-cli --disable-opencl --bit-depth=8 \
	${cross:+--cross-prefix=$cross} "${host[@]+"${host[@]}"}"
make -j"$jobs"
make install

mkdir "$work/libvpx/out"
cd "$work/libvpx/out"
CROSS=$cross ../configure --prefix="$prefix" --target=$vpx_target --enable-pic --enable-runtime-cpu-detect \
	--disable-vp8 --disable-vp9-decoder --disable-examples --disable-tools --disable-docs --disable-unit-tests
make -j"$jobs"
make install

cd "$work/opus"
./configure --prefix="$prefix" --disable-shared --enable-static --disable-doc --disable-extra-programs "${host[@]+"${host[@]}"}"
make -j"$jobs"
make install

cd "$work/lame"
./configure --prefix="$prefix" --disable-shared --enable-static --disable-frontend --disable-decoder "${host[@]+"${host[@]}"}"
make -j"$jobs"
make install

if [ -n "$cross" ]; then
	cat > "$work/mingw.txt" <<-MESON
		[binaries]
		c = '${cross}gcc'
		ar = '${cross}ar'
		strip = '${cross}strip'
		windres = '${cross}windres'
		[host_machine]
		system = 'windows'
		cpu_family = 'x86_64'
		cpu = 'x86_64'
		endian = 'little'
	MESON
fi
cd "$work/dav1d"
meson setup out --prefix="$prefix" --libdir=lib --buildtype=release --default-library=static \
	-Denable_tools=false -Denable_tests=false "${meson_args[@]+"${meson_args[@]}"}"
ninja -C out -j"$jobs" install

# Only what XenForo's InputRestrictions class allows as input, plus the outputs it creates.
video_decoders=h264,vp8,vp9,libdav1d,mpeg4,mpeg2video,mpeg1video,mjpeg,wmv1,wmv2,wmv3,vc1,theora,h263,h263p,flv,vp6f,vp6a,prores,png,webp
if [ "$INCLUDE_HEVC" = 1 ]; then video_decoders=$video_decoders,hevc; fi
audio_decoders=aac,mp3,mp3float,mp2,mp2float,opus,vorbis,flac,alac,ac3,eac3,dca,wmav1,wmav2,wmapro,amrnb,amrwb,nellymoser
audio_decoders=$audio_decoders,adpcm_swf,adpcm_ima_wav,adpcm_ms,pcm_s16le,pcm_s16be,pcm_s24le,pcm_s32le,pcm_f32le,pcm_u8
cd "$work/ffmpeg"
./configure --prefix="$prefix" --extra-version="${BUILD_REVISION}-xenforo" \
	--enable-gpl --disable-autodetect --disable-everything --disable-network --disable-doc --disable-debug --disable-ffplay \
	--enable-pic --enable-zlib --enable-libx264 --enable-libvpx --enable-libopus --enable-libmp3lame --enable-libdav1d \
	--enable-decoder="$video_decoders,$audio_decoders,wrapped_avframe" \
	--enable-encoder=libx264,libvpx_vp9,libopus,libmp3lame,aac,png,wrapped_avframe \
	--enable-demuxer=mov,matroska,avi,asf,asf_o,ogg,flv,mpegps,mpegvideo,mp3,wav,flac \
	--enable-muxer=mp4,mov,ipod,webm,mp3,image2,image2pipe,null \
	--enable-protocol=file,pipe --enable-indev=lavfi --enable-filters --enable-parsers --enable-bsfs \
	--pkg-config=pkg-config --pkg-config-flags=--static \
	--extra-cflags="$cflags -I$prefix/include" --extra-ldflags="$ldflags -L$prefix/lib" \
	"${ffmpeg_args[@]+"${ffmpeg_args[@]}"}" || { tail -40 ffbuild/config.log; exit 1; }
make -j"$jobs" ffmpeg$exe ffprobe$exe

package="$work/package"
mkdir "$package"
cp ffmpeg$exe ffprobe$exe COPYING.GPLv2 "$package/"
cp LICENSE.md "$package/LICENSE.ffmpeg.md"
cp ../x264/COPYING "$package/COPYING.x264"
cp ../libvpx/LICENSE "$package/LICENSE.libvpx"
cp ../opus/COPYING "$package/COPYING.opus"
cp ../dav1d/COPYING "$package/COPYING.dav1d"
cp ../lame/COPYING "$package/COPYING.lame"
cp ../zlib/LICENSE "$package/LICENSE.zlib"
case $platform in
	linux-*) cp /toolchain-sources/LICENSE.musl "$package/" ;;
	windows-*) cp /toolchain-sources/LICENSE.mingw-w64 "$package/" ;;
esac
cat > "$package/LICENSE.SOURCE.txt" <<TEXT
FFmpeg $FFMPEG_VERSION, build $BUILD_REVISION, built by XenForo Ltd. for $platform.

This software uses code of FFmpeg (https://ffmpeg.org), licensed under the GNU
General Public License version 2 or later (COPYING.GPLv2). FFmpeg isn't owned
by XenForo Ltd. It comes with no warranty.

The complete source code, with the build scripts, is available at no charge from:
https://downloads.xenforo.com/ffmpeg/$version/ffmpeg-$version-source.tar.gz

Configuration:
$(sed -n 's/^#define FFMPEG_CONFIGURATION "\(.*\)"$/\1/p' config.h)
TEXT

cd "$package"
if [ -n "$exe" ]; then
	archive="$root/dist/ffmpeg-$version-$platform.zip"
	rm -f "$archive"
	zip -qX "$archive" *
else
	archive="$root/dist/ffmpeg-$version-$platform.tar.gz"
	# XenForo's extractor refuses extended headers, which plain ustar never has.
	COPYFILE_DISABLE=1 tar --format=ustar -czf "$archive" *
fi
ls -l "$archive"
