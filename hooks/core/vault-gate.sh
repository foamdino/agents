#!/bin/sh
# Harness-neutral core for vault-gate.
# Stdin: normalized Stop event {session_id, active, cwd, tools, edits, edit_files}.
# Stdout: {decision: "block", reason} or empty.
[ "${VAULT:-1}" = 0 ] && exit 0

input=$(cat)
[ "$(printf '%s' "$input" | jq -r '.active // false')" = true ] && exit 0

tools=$(printf '%s' "$input" | jq -r '.tools // 0')
edits=$(printf '%s' "$input" | jq -r '.edits // 0')
[ "${edits:-0}" -ge 1 ] || [ "${tools:-0}" -ge "${VAULT_MIN_TOOLS:-5}" ] || exit 0

if [ -n "${HOOK_LOG_DIR:-}" ]; then
	mkdir -p "$HOOK_LOG_DIR" 2>/dev/null || true
	printf '%s' "$input" | jq -c --arg ts "$(date -u '+%FT%TZ')" \
		--argjson t "$tools" --argjson e "$edits" \
		'{timestamp: $ts, session_id, event: "vault-gate", tool_calls: $t, edits: $e, cwd}' \
		>>"$HOOK_LOG_DIR/agent-audit.log" 2>/dev/null || true
fi

printf '%s' "$input" | jq -c '{
  decision: "block",
  reason: "Vault check (session \(.session_id)). If this unit of work is finished and not waiting on the user, follow ~/.config/agents/vault.md: write or update a note in ~/thoughts/agent/, or say in one line that nothing is worth noting. If it is not finished, stop."
}'
