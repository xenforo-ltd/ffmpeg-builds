#!/usr/bin/env bash
# Downloads every pinned source into sources/ and checks it against versions.env.
. "$(dirname "$0")/lib.sh"
mkdir -p "$root/sources"
for name in $components; do
	file="$root/sources/$(source_file "$name")"
	[ -f "$file" ] || curl -fsSL --retry 3 -o "$file" "$(source_url "$name")"
	expected="${name}_SHA256"
	if [ "$(sha256 "$file")" != "${!expected}" ]; then
		echo "Checksum mismatch: $file" >&2
		exit 1
	fi
done
