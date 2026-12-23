FROM alpine:3.23
RUN apk add --no-cache bash build-base curl diffutils linux-headers meson nasm patch perl pkgconf samurai tar xz zip \
	&& if [ "$(uname -m)" = x86_64 ]; then apk add --no-cache mingw-w64-gcc; fi
COPY scripts/fetch-toolchain-sources.sh /usr/local/bin/
RUN fetch-toolchain-sources.sh /toolchain-sources
