#!/bin/sh
# Dispatch a hook through a harness adapter (claude | agy) and its shared core.
set -e

harness=$1
hook=$2
dir=$(CDPATH= cd -- "$(dirname "$0")/.." && pwd)
lib="$dir/lib"
core="$dir/core"

case "$hook" in
	html-no-external | artifact-scratchpad-only | snapshot-readonly | vault-guard | bash-guard)
		event=PreToolUse ;;
	retro-gate | vault-gate | nob-test-on-stop)
		event=Stop ;;
	weekly-due)
		event=SessionStart ;;
	*)
		echo "run.sh: unknown hook: $hook" >&2
		exit 2 ;;
esac

case "$harness" in
	claude) [ "${HOOK_LOG_DIR+set}" = set ] || HOOK_LOG_DIR="$HOME/.claude/hooks" ;;
	agy)    [ "${HOOK_LOG_DIR+set}" = set ] || HOOK_LOG_DIR="$HOME/.gemini/antigravity-cli/hooks" ;;
	*)
		echo "run.sh: unknown harness: $harness" >&2
		exit 2 ;;
esac
export HOOK_LOG_DIR

case "$event" in
	PreToolUse)
		jq -c --arg event PreToolUse -f "$lib/$harness-in.jq" |
			"$core/$hook.sh" |
			jq -nc --arg event PreToolUse -f "$lib/$harness-out.jq"
		;;
	Stop)
		norm=$(jq -c --arg event Stop -f "$lib/$harness-in.jq")
		[ -n "$norm" ] || norm='{}'
		if [ "$(printf '%s' "$norm" | jq -r '.skip // false')" = true ]; then
			jq -nc --arg event Stop -f "$lib/$harness-out.jq" </dev/null
			exit 0
		fi
		transcript=$(printf '%s' "$norm" | jq -r '.transcript_path // empty')
		if [ -n "$transcript" ] && [ -r "$transcript" ]; then
			summary=$(jq -nc -f "$lib/transcript-$harness.jq" "$transcript" 2>/dev/null ||
				printf '{"tools":0,"edits":0,"edit_files":[]}')
		else
			summary='{"tools":0,"edits":0,"edit_files":[]}'
		fi
		jq -nc --argjson n "$norm" --argjson s "$summary" \
			'($n + $s) | .active = ((.active // false) or (.stop_blocked // false))' |
			"$core/$hook.sh" |
			jq -nc --arg event Stop -f "$lib/$harness-out.jq"
		;;
	SessionStart)
		cat >/dev/null
		"$core/$hook.sh" |
			jq -nc --arg event SessionStart -f "$lib/$harness-out.jq"
		;;
esac
