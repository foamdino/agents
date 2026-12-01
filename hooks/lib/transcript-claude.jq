# Reduce a Claude Code transcript JSONL into per-turn counts and edited files
# since the last real user prompt (string content or text blocks only, not isMeta).
# Run as: jq -nc -f transcript-claude.jq <transcript.jsonl>
reduce inputs as $r ({tools: 0, edits: 0, edit_files: []};
  if $r.type == "user" and ($r.isMeta | not)
     and ($r.message.content | type == "string"
          or (type == "array" and all(.[]; .type == "text")))
  then {tools: 0, edits: 0, edit_files: []}
  elif $r.type == "assistant"
  then [$r.message.content[]? | select(.type == "tool_use")] as $t
    | .tools += ($t | length)
    | .edits += ([$t[] | select(.name | test("^(Edit|Write|MultiEdit|NotebookEdit)$"))] | length)
    | .edit_files += [$t[] | select(.name | test("^(Edit|Write|MultiEdit)$"))
                      | .input.file_path // empty]
  else . end)
| .edit_files |= unique
