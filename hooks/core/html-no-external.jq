# Core policy: refuse new content in an .html/.htm file that loads external resources.
# Stdin: normalized PreToolUse event. Stdout: {decision: "deny", reason} or empty.
def rules: [
  ["an external src (script, img, iframe, source, video, audio, embed, track, input)",
   "<(script|img|iframe|frame|source|video|audio|embed|track|input)\\b[^>]*\\bsrc(set)?\\s*=\\s*[\"']?\\s*(https?:)?//"],
  ["an external <link href> (stylesheet, font, preload, icon)",
   "<link\\b[^>]*\\bhref\\s*=\\s*[\"']?\\s*(https?:)?//"],
  ["an external <object data>",
   "<object\\b[^>]*\\bdata\\s*=\\s*[\"']?\\s*(https?:)?//"],
  ["a <form action> posting off the page",
   "<form\\b[^>]*\\baction\\s*=\\s*[\"']?\\s*(https?:)?//"],
  ["a CSS @import",
   "@import\\b"],
  ["a CSS url() to another origin",
   "url\\(\\s*[\"']?\\s*(https?:)?//"],
  ["a meta refresh",
   "http-equiv\\s*=\\s*[\"']?refresh"],
  ["a JS import from a URL",
   "\\bimport\\b[^;\\n]*[\"'](https?:)?//"],
  ["a JS network call (fetch, XMLHttpRequest, WebSocket, EventSource, sendBeacon, importScripts)",
   "\\b(fetch|XMLHttpRequest|WebSocket|EventSource|sendBeacon|importScripts)\\s*\\("]
];

(. // {})
| select(.kind == "write")
| (.path // "") as $f
| select($f | test("\\.html?$"; "i"))
| ((.texts // []) | join("\n")) as $t
| first(rules[] | select(.[1] as $re | $t | test($re; "i")) | .[0]) as $hit
| {
    decision: "deny",
    reason: "Blocked by html-no-external: the change to \($f) adds \($hit). Report-style HTML must be self-contained: inline the code, style or data instead."
  }
