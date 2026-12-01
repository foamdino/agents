#!/bin/sh
# Harness-neutral core for nob-test-on-stop.
# Stdin: normalized Stop event {session_id, active, cwd, tools, edits, edit_files}.
# Stdout: {decision: "block", reason} | {decision: "warn", message} or empty.
[ "${NOB_TEST:-1}" = 0 ] && exit 0

input=$(cat)
active=$(printf '%s' "$input" | jq -r '.active // false')
files=$(printf '%s' "$input" | jq -r '(.edit_files // [])[] | select(test("\\.[ch]$"))')
[ -n "$files" ] || exit 0

roots=$(printf '%s\n' "$files" | while IFS= read -r f; do
	d=$(dirname "$f")
	while [ "$d" != / ] && [ ! -f "$d/nob.c" ]; do d=$(dirname "$d"); done
	[ -f "$d/nob.c" ] && [ -x "$d/nob" ] && printf '%s\n' "$d"
done | sort -u)
[ -n "$roots" ] || exit 0

failed=""
for r in $roots; do
	out=$(cd "$r" && ./nob test 2>&1) || failed="$failed
== $r: ./nob test failed
$(printf '%s\n' "$out" | tail -25)"
done
[ -n "$failed" ] || exit 0

if [ "$active" = true ]; then
	jq -nc --arg m "nob-test-on-stop: tests still failing after the agent's retry.$failed" \
		'{decision: "warn", message: $m}'
else
	jq -nc --arg m "C files were edited and the tests fail. Fix them, or explain to the user why not, before stopping.$failed" \
		'{decision: "block", reason: $m}'
fi
