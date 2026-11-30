# OpenCode

**OpenCode** — the AI coding agent built for the terminal (the v2 line, https://opencode.ai).

Installs the official release binary into `/usr/local/bin/opencode` with SHA-256 verification against the release's `SHA256SUMS`. No Node.js or npm is involved: the v2 releases are self-contained binaries.

## Example usage

```jsonc
{
  "features": {
    "ghcr.io/dzharikhin/devcontainer-features/opencode:1": {
      "version": "latest"
    }
  }
}
```

## Options

| Options Id | Type | Default Value | Description |
|---|---|---|---|
| version | string | latest | Version of OpenCode to install from GitHub releases, e.g. 2.4.2 (a leading v is stripped). `latest` resolves to the newest v2 release through https://opencode.ai/update/api/latest/cli/npm — GitHub's own `latest` release still points at the v1 line, so it is never used. |

## How "latest" is resolved

OpenCode's GitHub "latest" release currently marks the **v1** line, while v2 is the actively developed one. This feature therefore resolves `version: "latest"` through the official update endpoint (`https://opencode.ai/update/api/latest/cli/npm`), which reports the newest v2 release. If the endpoint is unreachable, the install fails with a remediation to pin an explicit version.

A pinned version is downloaded from the matching `v<version>` GitHub release tag. Pinning a `1.x.y` version works too — the v1 line uses the same asset naming (only do that deliberately; the v2 config format differs).

## Assets and target detection

One archive per target is published per release, and the right one is picked automatically:

- OS/arch: `linux-x64`, `linux-arm64`, `darwin-x64`, `darwin-arm64`
- `-baseline` suffix on x64 when the CPU has no AVX2 (`/proc/cpuinfo` on Linux, `hw.optional.avx2_0` on macOS)
- `-musl` suffix on Linux when the libc is musl (Alpine: `/etc/alpine-release` or `ldd` reporting musl)
- Rosetta-translated processes on Apple Silicon select the `arm64` asset

## Integrity

Every download is verified against the release's `SHA256SUMS` before installation: a missing checksum file, an unlisted asset, or a mismatching hash aborts the install.

## OS support

Debian/Ubuntu base images install `curl`, `ca-certificates`, `tar` and `libstdc++6` via apt when missing (the common base images already ship them); Alpine installs the same set via apk (`libstdc++`/`libgcc` — the CLI links against the C++ runtime, which bare Alpine lacks); other bases must ship `curl` and `tar` (plus `unzip` on macOS).
