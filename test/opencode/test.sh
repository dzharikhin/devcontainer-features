#!/bin/bash

set -e

# Import test library for `check` command
source dev-container-features-test-lib

# The auto-generated test installs the feature with default options, so "latest"
# resolves through https://opencode.ai/update/api/latest/cli/npm and must yield a
# v2 binary (GitHub's own "latest" release is still the v1 line).

check "opencode is on PATH" bash -c 'command -v opencode'
check "opencode runs and reports a 2.x version" bash -c 'opencode --version | grep -Eq "2\.[0-9]+\.[0-9]+"'
check "opencode is the installed system binary" bash -c '[ "$(command -v opencode)" = "/usr/local/bin/opencode" ]'

# Report result
reportResults
