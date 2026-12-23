# FFmpeg builds for XenForo

This repository builds the copies of [FFmpeg](https://ffmpeg.org) that XenForo can install on a server. The builds are published at `downloads.xenforo.com`, each with its complete source code.

| Platform | Built on |
| --- | --- |
| Linux x86-64 and ARM64 | Alpine Linux in Docker, linked statically |
| Windows x86-64 | Alpine Linux in Docker, with mingw-w64 |
| macOS Apple silicon and Intel | macOS |

`versions.env` pins every source by version and SHA-256 checksum.

## Build and test one platform

Linux and Windows builds need Docker. macOS builds need Xcode's command line tools and `brew install meson nasm ninja pkgconf`.

```bash
scripts/build-in-docker.sh linux-aarch64   # or linux-x86_64, windows-x86_64
scripts/build.sh darwin-arm64              # or darwin-x86_64, on a Mac of that type
scripts/smoke-test.sh linux-aarch64        # on that platform
```

The archive is written to `dist/`.

## Licenses

The builds are covered by the GNU General Public License, version 2 or later, because they include x264 and FFmpeg's GPL code. Each archive contains the licenses of everything in it. FFmpeg is a trademark of [Fabrice Bellard](http://bellard.org), originator of the FFmpeg project. XenForo Ltd. doesn't own FFmpeg.
