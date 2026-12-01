# Reduce an Antigravity transcript JSONL into per-turn counts and edited files
# since the last explicit user prompt.
# Run as: jq -nc -f transcript-agy.jq <transcript.jsonl>
def unquote:
  if type == "string" then
    (try (fromjson | if type == "string" then . else empty end) catch .)
  else empty end;

reduce inputs as $r ({tools: 0, edits: 0, edit_files: [], stop_blocked: false};
  if $r.type == "USER_INPUT" and $r.source == "USER_EXPLICIT"
  then {tools: 0, edits: 0, edit_files: [], stop_blocked: false}
  elif $r.type == "SYSTEM_MESSAGE" and (($r.content // "") | contains("Stop hook blocked termination:"))
  then .stop_blocked = true
  elif $r.type == "PLANNER_RESPONSE" and ($r.tool_calls | type == "array")
  then $r.tool_calls as $t
    | .tools += ($t | length)
    | .edits += ([$t[] | select(.name | test("^(write_file|edit_file|write_to_file|replace_file_content|multi_replace_file_content)$"))] | length)
    | .edit_files += [$t[] | select(.name | test("^(write_file|edit_file|write_to_file|replace_file_content|multi_replace_file_content)$"))
                      | (.args.Path // .args.TargetFile) | unquote]
  else . end)
| .edit_files |= unique
