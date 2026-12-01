# Normalize Antigravity hook stdin JSON into the harness-agnostic event IR.
# Run as: jq -c --arg event <PreToolUse|Stop|SessionStart> -f agy-in.jq
(. // {}) |
if ($ARGS.named.event // "") == "PreToolUse" then
  (.toolCall.name // "") as $n
  | (.toolCall.args // {}) as $a
  | if $n == "run_command" then
      {event: "PreToolUse", kind: "exec", command: ($a.CommandLine // ""), cwd: (.cwd // "")}
    elif ($n | test("^(write_file|edit_file|write_to_file|replace_file_content|multi_replace_file_content)$")) then
      {
        event: "PreToolUse",
        kind: "write",
        path: ($a.Path // $a.TargetFile // ""),
        texts: ([$a.Content, $a.Replacement, $a.CodeContent, $a.ReplacementContent,
                 (($a.ReplacementChunks // [])[] | .ReplacementContent)]
                | map(select(type == "string"))),
        is_artifact: ($a.ArtifactMetadata != null),
        artifact_dir: (.artifactDirectoryPath // ""),
        cwd: (.cwd // "")
      }
    else
      {event: "PreToolUse", kind: "other", cwd: (.cwd // "")}
    end
elif ($ARGS.named.event // "") == "Stop" then
  {
    event: "Stop",
    session_id: (.conversationId // ""),
    active: ((.continuationActive // false) or ((.executionNum // 0) > 0)),
    skip: (.fullyIdle == false),
    cwd: (.cwd // ""),
    transcript_path: (.transcriptPath // "")
  }
else
  {event: ($ARGS.named.event // "")}
end
