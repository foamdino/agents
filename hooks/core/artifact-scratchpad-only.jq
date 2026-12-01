# Core policy: only scratchpad files may be published as artifacts; report HTML
# and files in project trees stay local.
# Stdin: normalized PreToolUse event. Stdout: {decision: "deny", reason} or empty.
def absolute($base): if startswith("/") then . else "\($base)/\(.)" end;
def claude_allowed:
  (startswith("/private/tmp/claude-") or startswith("/tmp/claude-"))
  and (test("(^|/)\\.\\.(/|$)") | not);

(. // {}) |
if .kind == "publish" then
  select((.action // "publish") == "publish")
  | (.cwd // "") as $cwd
  | ((.root // null) | if . == null then $cwd else absolute($cwd) end) as $base
  | (.publish_paths // [])
  | map(select(type == "string") | absolute($base))
  | first(.[] | select(claude_allowed | not)) as $bad
  | {
      decision: "deny",
      reason: "Blocked by artifact-scratchpad-only: \($bad) is outside the session scratchpad. Files in project trees are never published; build the page in the scratchpad if it is meant to be shared."
    }
elif .kind == "write" and (.is_artifact == true) then
  (.path // "") as $p
  | (.artifact_dir // "") as $adir
  | if ($p | test("\\.html?$"; "i")) then
      {
        decision: "deny",
        reason: "Blocked by artifact-scratchpad-only: \($p) is an HTML file. Report-style HTML must stay local and never be published as an artifact (~/.config/agents/AGENTS.md Report Rule)."
      }
    elif (($adir != "") and (($p | startswith($adir + "/")) | not)) or ($p | test("(^|/)\\.\\.(/|$)")) then
      {
        decision: "deny",
        reason: "Blocked by artifact-scratchpad-only: \($p) is outside the session artifact directory (\($adir)). Files in project trees are never published as artifacts."
      }
    else empty end
else
  empty
end
