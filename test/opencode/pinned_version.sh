#!/bin/bash

set -e

# Import test library for `check` command
source dev-container-features-test-lib

# Scenario: an explicitly pinned "version" installs exactly that release.

check "opencode is on PATH" bash -c 'command -v opencode'
check "opencode reports the pinned version" bash -c 'opencode --version | grep -q "2\.4\.2"'

# Report result
reportResults
