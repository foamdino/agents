# Normalize Claude Code hook stdin JSON into the harness-agnostic event IR.
# Run as: jq -c --arg event <PreToolUse|Stop|SessionStart> -f claude-in.jq
(. // {}) |
if ($ARGS.named.event // "") == "PreToolUse" then
  (.tool_name // "") as $n
  | (.tool_input // {}) as $in
  | if $n == "Bash" then
      {event: "PreToolUse", kind: "exec", command: ($in.command // ""), cwd: (.cwd // "")}
    elif ($n | test("^(Edit|Write|MultiEdit|NotebookEdit)$")) then
      {
        event: "PreToolUse",
        kind: "write",
        path: ($in.file_path // $in.notebook_path // ""),
        texts: ([$in.content, $in.new_string, (($in.edits // [])[] | .new_string)]
                | map(select(type == "string"))),
        is_artifact: false,
        artifact_dir: "",
        cwd: (.cwd // "")
      }
    elif $n == "Artifact" then
      {
        event: "PreToolUse",
        kind: "publish",
        action: ($in.action // "publish"),
        root: ($in.root // null),
        cwd: (.cwd // ""),
        publish_paths: ([
          $in.file_path,
          ($in.file_paths // [])[],
          (($in.files // []) | if type == "object" then .[] else .[] end
            | if type == "string" then .
              elif type == "object" and has("artifact") then empty
              elif type == "object" then (.from // .path // empty)
              else empty end)
        ] | map(select(type == "string")))
      }
    else
      {event: "PreToolUse", kind: "other", cwd: (.cwd // "")}
    end
elif ($ARGS.named.event // "") == "Stop" then
  {
    event: "Stop",
    session_id: (.session_id // ""),
    active: (.stop_hook_active // false),
    cwd: (.cwd // ""),
    transcript_path: (.transcript_path // "")
  }
else
  {event: ($ARGS.named.event // "")}
end
