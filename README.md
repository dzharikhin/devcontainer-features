# devcontainer-features

Personal dev container features, published to `ghcr.io/dzharikhin/devcontainer-features`.

## Features

| Feature | Version | Description |
|---|---|---|
| [OpenCode](src/opencode/README.md) | 1.0.0 | OpenCode AI coding agent for the terminal (v2 line), installed from GitHub release assets with SHA-256 verification. |

## Usage

Add a feature to your `devcontainer.json`:

```jsonc
{
  "features": {
    "ghcr.io/dzharikhin/devcontainer-features/opencode:1": {
      "version": "latest"
    }
  }
}
```

The packages are published anonymously-pullable from ghcr.io.

## Development

```sh
# Install the devcontainer CLI
npm install -g @devcontainers/cli

# Test the feature against a base image (runs test/opencode/test.sh and the scenarios)
devcontainer features test -f opencode -i mcr.microsoft.com/devcontainers/base:ubuntu .
```

Releases happen automatically on push to `master` via `devcontainers/action@v1`.

## License

[MIT](LICENSE)
