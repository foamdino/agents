# Agent hooks

Shared policy cores in `core/`, harness I/O and transcript adapters in `lib/`, and thin
entry points for Claude Code (`<hook>.sh`) and Antigravity (`agy/<hook>.sh`). Logs stay
outside the repo (`~/.claude/hooks/agent-audit.log` for Claude Code,
`~/.gemini/antigravity-cli/hooks/agent-audit.log` for Antigravity; override with
`HOOK_LOG_DIR`).

| Hook | Event | Does |
|---|---|---|
| `html-no-external.sh` | PreToolUse (file write/edit) | report HTML must be self-contained |
| `artifact-scratchpad-only.sh` | PreToolUse (Artifact / file write with `ArtifactMetadata`) | only scratchpad files are published; report HTML never published |
| `snapshot-readonly.sh` | PreToolUse (file write/edit + shell) | `~/thg-src/<org>/` is read-only |
| `vault-guard.sh` | PreToolUse (file write/edit + shell) | `~/thoughts` is read-only except `agent/` |
| `bash-guard.sh` | PreToolUse (shell) | no package installs; no make/cmake under `nob.c`; `endpoints.sh` before grepping `@*Mapping`; no unquoted `=word` (zsh) |
| `retro-gate.sh` | Stop | retrospective after long tasks (`../retro.md`) |
| `vault-gate.sh` | Stop | vault note after a unit of work (`../vault.md`) |
| `nob-test-on-stop.sh` | Stop | `./nob test` when C files were edited |
| `weekly-due.sh` | SessionStart | reminder when the weekly review (`../weekly.md`) is 7+ days old |
| `statusline.sh` | Claude Code `statusLine` only | claude.ai usage left in the 5-hour and 7-day windows, with reset times |

Test:
- Claude Code: `~/.config/agents/tools/hook-test.sh <hook.sh> tests/<hook>.tsv`
- Antigravity: `~/.config/agents/tools/hook-test.sh --harness agy agy/<hook.sh> tests/agy-<hook>.tsv`

Conventions are in `../AGENTS.md` (Claude Code hooks).

## Claude Code registration (`~/.claude/settings.json`)

`settings.json` is not tracked (it also holds model and plugin state). To rebuild the wiring,
merge this `hooks` block into `~/.claude/settings.json`:

```json
"hooks": {
  "PreToolUse": [
    {"matcher": "Edit|Write|MultiEdit", "hooks": [{"type": "command", "command": "~/.config/agents/hooks/html-no-external.sh"}]},
    {"matcher": "Artifact", "hooks": [{"type": "command", "command": "~/.config/agents/hooks/artifact-scratchpad-only.sh"}]},
    {"matcher": "Edit|Write|MultiEdit|NotebookEdit|Bash", "hooks": [
      {"type": "command", "command": "~/.config/agents/hooks/snapshot-readonly.sh"},
      {"type": "command", "command": "~/.config/agents/hooks/vault-guard.sh"}
    ]},
    {"matcher": "Bash", "hooks": [{"type": "command", "command": "~/.config/agents/hooks/bash-guard.sh"}]}
  ],
  "Stop": [
    {"hooks": [
      {"type": "command", "command": "~/.config/agents/hooks/retro-gate.sh", "timeout": 30},
      {"type": "command", "command": "~/.config/agents/hooks/vault-gate.sh", "timeout": 30},
      {"type": "command", "command": "~/.config/agents/hooks/nob-test-on-stop.sh", "timeout": 300}
    ]}
  ],
  "SessionStart": [
    {"matcher": "startup", "hooks": [{"type": "command", "command": "~/.config/agents/hooks/weekly-due.sh", "timeout": 10}]}
  ]
}
```

and the status line, at the top level of the same file:

```json
"statusLine": {"type": "command", "command": "~/.config/agents/hooks/statusline.sh"}
```

## Antigravity registration (`~/.gemini/config/`)

Global wiring (outside this repo):
- `~/.gemini/config/AGENTS.md` → symlink to `~/.config/agents/AGENTS.md`
- `~/.gemini/config/skills` → symlink to `~/.config/agents/skills`
- `~/.gemini/config/hooks.json` → registers `~/.config/agents/hooks/agy/<hook>.sh` under `PreToolUse` (grouped with `matcher`), `Stop` (flat array), and `SessionStart` (flat array).
