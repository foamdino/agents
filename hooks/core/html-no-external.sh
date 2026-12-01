#!/bin/sh
# Harness-neutral core for html-no-external.
exec jq -c -f "$(dirname "$0")/html-no-external.jq"
