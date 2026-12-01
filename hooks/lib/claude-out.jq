# Format a normalized hook decision into Claude Code hook stdout JSON.
# Run as: jq -nc --arg event <PreToolUse|Stop|SessionStart> -f claude-out.jq
(first(inputs) // null) as $r |
($ARGS.named.event // "") as $ev |
if $r == null then empty
elif $ev == "PreToolUse" then
  if $r.decision == "deny" then
    {hookSpecificOutput: {
      hookEventName: "PreToolUse",
      permissionDecision: "deny",
      permissionDecisionReason: $r.reason
    }}
  else empty end
elif $ev == "Stop" then
  if $r.decision == "block" then
    {decision: "block", reason: $r.reason}
  elif $r.decision == "warn" then
    {systemMessage: $r.message}
  else empty end
elif $ev == "SessionStart" then
  if ($r.context // "") != "" then
    {hookSpecificOutput: {
      hookEventName: "SessionStart",
      additionalContext: $r.context
    }}
  else empty end
else empty end
