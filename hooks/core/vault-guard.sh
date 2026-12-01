#!/bin/sh
# Harness-neutral core for vault-guard.
exec jq -c --arg home "$HOME" -f "$(dirname "$0")/vault-guard.jq"
