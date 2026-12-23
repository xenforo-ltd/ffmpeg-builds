# Sourced by the other scripts.
set -euo pipefail
root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
. "$root/versions.env"

components="FFMPEG X264 LIBVPX OPUS DAV1D LAME ZLIB"

# Always three numbers, so 9.1.0-2 sorts below 9.1.1-1 in PHP's version_compare().
release_version() {
	case $FFMPEG_VERSION in
		*.*.*) echo "$FFMPEG_VERSION-$BUILD_REVISION" ;;
		*) echo "$FFMPEG_VERSION.0-$BUILD_REVISION" ;;
	esac
}

source_file() {
	case $1 in
		FFMPEG) echo "ffmpeg-$FFMPEG_VERSION.tar.xz" ;;
		X264) echo "x264-$X264_VERSION.tar.gz" ;;
		LIBVPX) echo "libvpx-$LIBVPX_VERSION.tar.gz" ;;
		OPUS) echo "opus-$OPUS_VERSION.tar.gz" ;;
		DAV1D) echo "dav1d-$DAV1D_VERSION.tar.xz" ;;
		LAME) echo "lame-$LAME_VERSION.tar.gz" ;;
		ZLIB) echo "zlib-$ZLIB_VERSION.tar.gz" ;;
	esac
}

source_url() {
	case $1 in
		FFMPEG) echo "https://ffmpeg.org/releases/ffmpeg-$FFMPEG_VERSION.tar.xz" ;;
		X264) echo "https://code.videolan.org/videolan/x264/-/archive/$X264_VERSION/x264-$X264_VERSION.tar.gz" ;;
		LIBVPX) echo "https://github.com/webmproject/libvpx/archive/refs/tags/v$LIBVPX_VERSION.tar.gz" ;;
		OPUS) echo "https://downloads.xiph.org/releases/opus/opus-$OPUS_VERSION.tar.gz" ;;
		DAV1D) echo "https://downloads.videolan.org/pub/videolan/dav1d/$DAV1D_VERSION/dav1d-$DAV1D_VERSION.tar.xz" ;;
		LAME) echo "https://downloads.sourceforge.net/project/lame/lame/$LAME_VERSION/lame-$LAME_VERSION.tar.gz" ;;
		ZLIB) echo "https://github.com/madler/zlib/releases/download/v$ZLIB_VERSION/zlib-$ZLIB_VERSION.tar.gz" ;;
	esac
}

sha256() {
	if command -v sha256sum >/dev/null; then sha256sum "$1"; else shasum -a 256 "$1"; fi | cut -d' ' -f1
}
