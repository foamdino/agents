# Format a normalized hook decision into Antigravity hook stdout JSON.
# Run as: jq -nc --arg event <PreToolUse|Stop|SessionStart> -f agy-out.jq
(first(inputs) // null) as $r |
($ARGS.named.event // "") as $ev |
if $ev == "PreToolUse" then
  if $r != null and $r.decision == "deny" then
    {decision: "deny", reason: $r.reason}
  else
    {decision: "allow"}
  end
elif $ev == "Stop" then
  if $r != null and $r.decision == "block" then
    {decision: "continue", reason: $r.reason}
  else
    {}
  end
elif $ev == "SessionStart" then
  if $r != null and ($r.context // "") != "" then
    {injectSteps: [{systemMessage: {systemMessage: $r.context}}]}
  else
    {}
  end
else
  {}
end
