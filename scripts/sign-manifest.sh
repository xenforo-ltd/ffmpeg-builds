#!/usr/bin/env bash
# Signs dist/manifest.json with the Ed25519 private key (PEM) in FFMPEG_SIGNING_KEY.
# XenForo verifies the signature over compact JSON with sorted keys, which is what jq -cS prints for ASCII text.
. "$(dirname "$0")/lib.sh"
: "${FFMPEG_SIGNING_KEY:?}"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
(umask 077 && printf '%s\n' "$FFMPEG_SIGNING_KEY" > "$tmp/key.pem")
if LC_ALL=C grep -q '[^ -~[:space:]]' "$root/dist/manifest.json"; then
	echo "The manifest must be plain ASCII." >&2
	exit 1
fi
jq -cSj . "$root/dist/manifest.json" > "$tmp/payload"
openssl pkeyutl -sign -rawin -inkey "$tmp/key.pem" -in "$tmp/payload" -out "$root/dist/manifest.json.sig"
openssl pkey -in "$tmp/key.pem" -pubout -out "$tmp/public.pem"
openssl pkeyutl -verify -rawin -pubin -inkey "$tmp/public.pem" -in "$tmp/payload" -sigfile "$root/dist/manifest.json.sig"
# Stops a release signed with a key that no XenForo version trusts.
actual=$(openssl pkey -pubin -in "$tmp/public.pem" -outform DER | tail -c 32 | base64)
if [ "$actual" != "$(cat "$root/signing-key.pub")" ]; then
	echo "This key doesn't match signing-key.pub." >&2
	exit 1
fi
