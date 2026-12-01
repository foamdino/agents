#!/bin/sh
# Harness-neutral core for artifact-scratchpad-only.
exec jq -c -f "$(dirname "$0")/artifact-scratchpad-only.jq"
