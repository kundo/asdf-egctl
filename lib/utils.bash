#!/usr/bin/env bash

set -euo pipefail

REPO="envoyproxy/gateway"

fail() {
	echo "asdf-egctl: $*" >&2
	exit 1
}

github_api() {
	local url="$1"
	local -a headers=(-H "Accept: application/vnd.github+json")
	if [[ -n "${GITHUB_API_TOKEN:-}" ]]; then
		headers+=(-H "Authorization: Bearer ${GITHUB_API_TOKEN}")
	fi
	curl -fsSL "${headers[@]}" "$url"
}

# Only vX.Y.Z tags count: this drops release candidates and the moving "latest" tag.
list_stable_versions() {
	git ls-remote --tags --refs "https://github.com/${REPO}.git" |
		sed -n 's|.*refs/tags/v\([0-9][0-9]*\.[0-9][0-9]*\.[0-9][0-9]*\)$|\1|p' |
		sort -t. -k1,1n -k2,2n -k3,3n
}

platform_os() {
	case "$(uname -s)" in
	Darwin) echo darwin ;;
	Linux) echo linux ;;
	*) fail "unsupported OS: $(uname -s)" ;;
	esac
}

platform_arch() {
	case "$(uname -m)" in
	x86_64 | amd64) echo amd64 ;;
	aarch64 | arm64) echo arm64 ;;
	*) fail "unsupported architecture: $(uname -m)" ;;
	esac
}

asset_digest() {
	local version="$1" asset="$2"
	command -v jq >/dev/null || fail "jq is required to read the release digest from the GitHub API"
	github_api "https://api.github.com/repos/${REPO}/releases/tags/v${version}" |
		jq -r --arg name "$asset" '.assets[] | select(.name == $name) | .digest // empty'
}

sha256_of() {
	if command -v sha256sum >/dev/null; then
		sha256sum "$1" | cut -d' ' -f1
	else
		shasum -a 256 "$1" | cut -d' ' -f1
	fi
}

# Downloads url, checks it against digest ("sha256:<hex>") and unpacks the egctl binary into dest.
# dest is left untouched unless every step succeeds.
# Runs in a subshell so that the EXIT trap removes the temporary directory also when fail exits.
fetch_verified_egctl() (
	local url="$1" digest="$2" dest="$3"
	[[ "$digest" == sha256:* ]] || fail "no sha256 digest for $url (got '${digest}'), refusing to install"

	local tmp
	tmp="$(mktemp -d)"
	# shellcheck disable=SC2064 # expand tmp now
	trap "rm -rf '$tmp'" EXIT

	curl -fsSL -o "$tmp/egctl.tar.gz" "$url" || fail "download failed: $url"

	local actual
	actual="$(sha256_of "$tmp/egctl.tar.gz")"
	[[ "sha256:${actual}" == "$digest" ]] || fail "checksum mismatch for $url: expected ${digest}, got sha256:${actual}"

	tar -xzf "$tmp/egctl.tar.gz" -C "$tmp"
	local binary
	binary="$(find "$tmp/bin" -type f -name egctl | head -n1)"
	[[ -n "$binary" ]] || fail "no egctl binary in $url"

	mkdir -p "$dest"
	mv "$binary" "$dest/egctl"
	chmod +x "$dest/egctl"
)
