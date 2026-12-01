# Core policy: ~/thg-src/<org>/ is a read-only snapshot; estate/ and root files stay writable.
# Run as: jq -c --arg root "$root" --arg orgs "$orgs" -f snapshot-readonly.jq
def deny($what): {
  decision: "deny",
  reason: "Blocked by snapshot-readonly: \($what) is in the read-only ~/thg-src snapshot (thg-src/AGENTS.md: do not modify any repo under <org>/). Write analysis files at the thg-src root or in estate/."
};

(. // {})
| ($ARGS.named.root // "") as $root
| ($ARGS.named.orgs // "") as $orgs
| select($root != "" and $orgs != "")
| ("(\($root)|~/thg-src|\\$HOME/thg-src|\\$\\{HOME\\}/thg-src)/(\($orgs))(/|$)") as $abs
| ("(\($abs)|(?<![^\\s\"\\x27=])\\.\\./(\($orgs))/)") as $any
| if .kind == "exec" then
    (.command // "") as $c
    | ($c | (test("(>>?|\\btee\\s+(-a\\s+)?)\\s*[\"\\x27]?\($any)")
        or (test("(^|[;&|(]\\s*)(sudo\\s+)?(sed\\s+(-[a-zA-Z]*\\s+)*-i|perl\\s+-[a-zA-Z]*i|rm|mv|touch|truncate|mkdir|chmod|ln)\\b") and test($any))
        or test("(^|[;&|(]\\s*)(cp|rsync|install)\\b[^;&|]*\\s[\"\\x27]?\($any)[^\\s;&|]*\\s*($|[;&|])"))
    ) as $hit
    | if $hit then deny("the command `\($c | .[0:120])`") else empty end
  elif .kind == "write" then
    (.path // "") as $p
    | if ($p | test("^\($abs)")) then deny($p) else empty end
  else
    empty
  end
