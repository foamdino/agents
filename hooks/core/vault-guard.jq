# Core policy: deny writes to ~/thoughts outside ~/thoughts/agent/.
# Run as: jq -c --arg home "$HOME" -f vault-guard.jq
def deny($what): {
  decision: "deny",
  reason: "Blocked by vault-guard: \($what) is the user's own vault note. Agents write only in ~/thoughts/agent/ (~/.config/agents/vault.md)."
};

(. // {})
| ($ARGS.named.home // "") as $home
| select($home != "")
| ("(\($home)|~|\\$HOME|\\$\\{HOME\\})/thoughts/(?!agent(/|$))") as $prot
| if .kind == "exec" then
    (.command // "") as $c
    | ($c | (test("(>>?|\\btee\\s+(-a\\s+)?)\\s*[\"\\x27]?\($prot)")
        or (test("(^|[;&|(]\\s*)(sudo\\s+)?(sed\\s+(-[a-zA-Z]*\\s+)*-i|perl\\s+-[a-zA-Z]*i|rm|mv|touch|truncate|mkdir|chmod|ln)\\b") and test($prot))
        or test("(^|[;&|(]\\s*)(cp|rsync|install)\\b[^;&|]*\\s(\"\($prot)[^\"]*\"|\\x27\($prot)[^\\x27]*\\x27|\($prot)[^\\s;&|]*)\\s*($|[;&|])"))
    ) as $hit
    | if $hit then deny("the command `\($c | .[0:120])`") else empty end
  elif .kind == "write" then
    (.path // "") as $p
    | if ($p | test("^\($prot)")) then deny($p) else empty end
  else
    empty
  end
