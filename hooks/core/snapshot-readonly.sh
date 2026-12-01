#!/bin/sh
# Harness-neutral core for snapshot-readonly.
# THG_SRC_ROOT overrides $HOME/thg-src (for tests).
root="${THG_SRC_ROOT:-$HOME/thg-src}"
orgs=$(cd "$root" 2>/dev/null && for d in */; do
	[ -d "$d" ] || continue
	d=${d%/}
	[ "$d" = estate ] || printf '%s|' "$d"
done)
[ -n "$orgs" ] || exit 0
orgs=${orgs%|}

exec jq -c --arg root "$root" --arg orgs "$orgs" -f "$(dirname "$0")/snapshot-readonly.jq"
