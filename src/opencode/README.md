
# OpenCode (opencode)

OpenCode AI coding agent for the terminal (the v2 line). Installs the release binary with SHA-256 verification; 'latest' resolves to the newest v2 via the official update endpoint.

## Example Usage

```json
"features": {
    "ghcr.io/dzharikhin/devcontainer-features/opencode:1": {}
}
```

## Options

| Options Id | Description | Type | Default Value |
|-----|-----|-----|-----|
| version | Version of OpenCode to install from GitHub releases, e.g. 2.4.2 (a leading v is stripped). 'latest' resolves to the newest v2 release through https://opencode.ai/update/api/latest/cli/npm — GitHub's own 'latest' release still points at the v1 line, so it is never used. | string | latest |



---

_Note: This file was auto-generated from the [devcontainer-feature.json](https://github.com/dzharikhin/devcontainer-features/blob/main/src/opencode/devcontainer-feature.json).  Add additional notes to a `NOTES.md`._
