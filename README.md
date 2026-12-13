# asdf-egctl

An [asdf](https://asdf-vm.com) plugin for `egctl`, the CLI of [Envoy Gateway](https://github.com/envoyproxy/gateway).
It installs the release binaries for macOS and Linux on amd64 and arm64.

## Install

```shell
asdf plugin add egctl <path or git URL of this repo>
asdf list all egctl
asdf install egctl 1.10.1
```

Write versions without the leading `v`, as `asdf list all egctl` prints them:

```text
# .tool-versions
egctl 1.10.1
```

`egctl v1.10.1` fails with a message that says so. Release candidates are not listed.

## Tab completion

`egctl completion zsh` (or `bash`, `fish`, `powershell`) prints a completion script. The asdf shim
runs egctl only where a version is set, and elsewhere it prints "No version is set for command
egctl" with exit status 0, so `eval "$(egctl completion zsh)"` in `.zshrc` breaks silently when the
shell starts outside such a directory. Generate the script once in a directory that sets a version
instead:

```shell
mkdir -p ~/.cache/zsh
egctl completion zsh > ~/.cache/zsh/egctl-completion.zsh
```

and source it in `.zshrc`, after `compinit`:

```shell
[[ -f ~/.cache/zsh/egctl-completion.zsh ]] && source ~/.cache/zsh/egctl-completion.zsh
```

The script calls `egctl __complete` on each Tab, so it follows the version asdf selects in the
current directory and does not need to be regenerated when the version changes.

## Requirements

bash, git, curl, tar, jq, and `sha256sum` or `shasum`.

The plugin calls the GitHub API once per install to read the asset digest. Set `GITHUB_API_TOKEN`
if you hit the anonymous rate limit; it is sent as a bearer token and is never required.

## Verification

Envoy Gateway publishes no checksum file. The plugin reads the sha256 digest that GitHub records
for each release asset (`.assets[].digest` in the release API) and refuses to install when the
downloaded tarball does not match it or when the digest is missing. Releases before v1.4.1 have no
digest, so they cannot be installed with this plugin.

This guards against corrupt or truncated downloads. It does not protect against a compromised
release: the digest comes from the same GitHub release as the tarball.

`test/fetch_verified_egctl.bash` checks the gate against a local tarball (no network):

```shell
bash test/fetch_verified_egctl.bash
```
