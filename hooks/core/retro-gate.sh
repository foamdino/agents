#!/bin/sh
# Harness-neutral core for retro-gate.
# Stdin: normalized Stop event {session_id, active, cwd, tools, edits, edit_files}.
# Stdout: {decision: "block", reason} or empty.
[ "${RETRO:-1}" = 0 ] && exit 0

input=$(cat)
[ "$(printf '%s' "$input" | jq -r '.active // false')" = true ] && exit 0

count=$(printf '%s' "$input" | jq -r '.tools // 0')
[ "${count:-0}" -ge "${RETRO_MIN_TOOLS:-25}" ] || exit 0

if [ -n "${HOOK_LOG_DIR:-}" ]; then
	mkdir -p "$HOOK_LOG_DIR" 2>/dev/null || true
	printf '%s' "$input" | jq -c --arg ts "$(date -u '+%FT%TZ')" --argjson n "$count" \
		'{timestamp: $ts, session_id, event: "retro-gate", tool_calls: $n, cwd}' \
		>>"$HOOK_LOG_DIR/agent-audit.log" 2>/dev/null || true
fi

jq -nc --arg n "$count" '{
  decision: "block",
  reason: "Long task (\($n) tool calls). Before stopping, run the retrospective in ~/.config/agents/retro.md: read it, follow it, append any proposals to ~/.config/agents/retro/inbox.md, then stop."
}'
