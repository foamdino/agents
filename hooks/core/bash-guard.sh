#!/bin/sh
# Harness-neutral core for bash-guard.
# Stdin: normalized PreToolUse event. Stdout: {decision: "deny", reason} or empty.
input=$(cat)
kind=$(printf '%s' "$input" | jq -r '.kind // ""')
[ "$kind" = exec ] || exit 0

cmd=$(printf '%s' "$input" | jq -r '.command // ""')
cwd=$(printf '%s' "$input" | jq -r '.cwd // ""')

deny() {
	jq -nc --arg r "Blocked by bash-guard: $1" '{decision: "deny", reason: $r}'
	exit 0
}

start='(^|[;&|(][[:space:]]*)(sudo[[:space:]]+)?'
if printf '%s' "$cmd" | grep -Eq "${start}((brew|pip3?|npm|pnpm|yarn|cargo|gem|go)[[:space:]]+(install|add|i)([[:space:]]|$)|python3?[[:space:]]+-m[[:space:]]+pip[[:space:]]+install|uv[[:space:]]+(pip|tool)[[:space:]]+install|uv[[:space:]]+add)"; then
	deny "installing packages needs the user's confirmation (Dependency Rule). Tell the user which tool or package would help and the command to install it, and let them run it."
fi

args='[[:space:]]+([^;&|]*[[:space:]])?'
if printf '%s' "$cmd" | grep -Eq "${start}((pacman|paru|yay)${args}(-S[^[:space:]sigl]*|--sync|-U[^[:space:]]*|--upgrade)|(apt|apt-get|aptitude|yum|dnf|port|snap|flatpak)${args}(install|reinstall|upgrade|dist-upgrade|full-upgrade)|zypper${args}(install|in)|apk${args}add)([[:space:]]|$)"; then
	deny "installing packages needs the user's confirmation (Dependency Rule). Tell the user which tool or package would help and the command to install it, and let them run it."
fi

if printf '%s' "$cmd" | grep -Eq "${start}(rg|grep)[[:space:]].*@[^[:space:]]*Mapping" &&
	! printf '%s' "$cmd" | grep -Eq '\.java([[:space:]]|$)|# not in scan'; then
	deny "list REST endpoints with ~/.config/agents/tools/endpoints.sh ~/thg-src/estate/db/current.db <repo> (AGENTS.md Code Intelligence). Grep a single .java file to read a line it flags as truncated; if the repo is not in the scan, add the comment '# not in scan' to the command."
fi

# Drop heredoc bodies (zsh does no =cmd expansion inside them, quoted delimiter
# or not), then quoted strings, then look for a word starting with "=".
nobodies=$(printf '%s\n' "$cmd" | awk -v q="'" '
	BEGIN { i = 0; n = 0; re = "<<-?[ \t]*[\"" q "]?[A-Za-z_][A-Za-z0-9_]*[\"" q "]?" }
	i < n {
		line = $0
		if (tabs[i]) sub(/^\t+/, "", line)
		if (line == delim[i]) i++
		next
	}
	{
		print
		s = $0
		gsub(/<<</, "", s)
		while (match(s, re)) {
			tok = substr(s, RSTART + 2, RLENGTH - 2)
			s = substr(s, RSTART + RLENGTH)
			tabs[n] = (substr(tok, 1, 1) == "-")
			gsub("[-\"" q " \t]", "", tok)
			delim[n++] = tok
		}
	}')
unquoted=$(printf '%s' "$nobodies" | sed -E "s/'[^']*'//g; s/\"[^\"]*\"//g")
if printf '%s' "$unquoted" | grep -Eq '[[:space:]]=[^[:space:]]' &&
	! printf '%s' "$unquoted" | grep -Fq '[['; then
	deny "the shell is zsh, where an unquoted word starting with '=' (echo =====, [ a == b ]) is =cmd expansion and fails the whole command. Quote it: echo '=====', or use [ a = b ]."
fi

if printf '%s' "$cmd" | grep -Eq "${start}(make|cmake)([[:space:]]|$)"; then
	top=$(git -C "${cwd:-.}" rev-parse --show-toplevel 2>/dev/null)
	if [ -f "$cwd/nob.c" ] || { [ -n "$top" ] && [ -f "$top/nob.c" ]; }; then
		deny "this project builds with nob (./nob, ./nob test), not make/cmake."
	fi
fi
