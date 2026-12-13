#!/usr/bin/env bash

# Runs fetch_verified_egctl against a local tarball laid out like a release asset,
# so the checksum gate is tested without the network or a 80 MB download.

set -euo pipefail

# shellcheck source=SCRIPTDIR/../lib/utils.bash
source "$(dirname "${BASH_SOURCE[0]}")/../lib/utils.bash"

work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT

mkdir -p "$work/src/bin/darwin/arm64"
printf '#!/bin/sh\necho v0.0.0\n' >"$work/src/bin/darwin/arm64/egctl"
tar -czf "$work/egctl.tar.gz" -C "$work/src" bin
url="file://$work/egctl.tar.gz"
mkdir "$work/tmp"
good="sha256:$(sha256_of "$work/egctl.tar.gz")"
wrong="sha256:$(printf '0%.0s' {1..64})"

failures=0
check() {
	local name="$1" expected="$2" digest="$3" dest="$work/dest-$1"
	local status=0
	(TMPDIR="$work/tmp" fetch_verified_egctl "$url" "$digest" "$dest") || status=$?

	if [[ "$expected" == ok && "$status" -eq 0 && -x "$dest/egctl" ]]; then
		echo "PASS $name: installed"
	elif [[ "$expected" == refused && "$status" -ne 0 && ! -e "$dest" ]]; then
		echo "PASS $name: refused, nothing written"
	else
		echo "FAIL $name: status $status, dest: $(ls -A "$dest" 2>&1)"
		failures=$((failures + 1))
	fi
}

check matching_digest ok "$good"
check wrong_digest refused "$wrong"
check missing_digest refused ""

leftover="$(ls -A "$work/tmp")"
[[ -z "$leftover" ]] || {
	echo "FAIL temporary files left behind: $leftover"
	failures=$((failures + 1))
}

exit "$failures"
