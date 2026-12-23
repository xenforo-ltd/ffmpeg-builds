#!/usr/bin/env bash
# Uploads dist/ to R2. The manifest goes last, so a site never sees it before the files it lists.
# Needs AWS_ACCESS_KEY_ID, AWS_SECRET_ACCESS_KEY, R2_ENDPOINT and R2_BUCKET.
. "$(dirname "$0")/lib.sh"
: "${R2_ENDPOINT:?}" "${R2_BUCKET:?}"
export AWS_DEFAULT_REGION=auto AWS_REQUEST_CHECKSUM_CALCULATION=when_required AWS_RESPONSE_CHECKSUM_VALIDATION=when_required
version=$(release_version)
s3() { aws --endpoint-url "$R2_ENDPOINT" "$@"; }

count=$(s3 s3api list-objects-v2 --bucket "$R2_BUCKET" --prefix "ffmpeg/$version/" --query 'length(Contents || `[]`)' --output text)
if [ "$count" != 0 ]; then
	echo "ffmpeg/$version/ already exists. Published files never change: raise BUILD_REVISION." >&2
	exit 1
fi
for file in "$root/dist/ffmpeg-$version-"*; do
	s3 s3 cp "$file" "s3://$R2_BUCKET/ffmpeg/$version/$(basename "$file")" --cache-control 'public, max-age=31536000, immutable'
done
for file in manifest.json.sig manifest.json; do
	s3 s3 cp "$root/dist/$file" "s3://$R2_BUCKET/ffmpeg/$version/$file" --cache-control 'public, max-age=31536000, immutable'
done
for file in manifest.json.sig manifest.json; do
	s3 s3 cp "$root/dist/$file" "s3://$R2_BUCKET/ffmpeg/$file" --cache-control no-store
done
