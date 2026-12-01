#!/usr/bin/env python3
"""Rebuild files under a directory from Claude Code transcripts.

For every file under PREFIX, takes the latest whole-file snapshot the transcripts hold and
writes it into OUT (which must not exist or be empty). Never touches PREFIX itself.

Snapshots come from each tool result's `toolUseResult`:
  write  Write result: the content written
  edit   Edit/MultiEdit result: `originalFile` (the file on disk just before the edit, so
         shell changes made earlier are included) with the edit applied
  read   a Read of the whole file (from line 1, every line)

Then lists every Bash command that mentions PREFIX, looks like it wrote there (>, >>, tee,
sed -i, mv, rm, cp, python) and ran after the last snapshot of a file it names, or names
no file: those changes are not in OUT and need checking by hand.
Exit 0 if no such commands, 1 if any, 2 on bad arguments.
"""
import argparse, glob, json, os, re, sys

WRITEISH = re.compile(r"((^|[^0-9&>])>{1,2}\s*(?!/dev/null|&)\S|\btee\b|\bmv\b|\brm\b|\bcp\b|\bsed\s+-i|\bpython3?\b|\.sh\s+apply)")


def apply_edits(s, edits):
    for e in edits:
        o, n = e.get("oldString", e.get("old_string")), e.get("newString", e.get("new_string"))
        if o is None or n is None or o not in s:
            return None
        s = s.replace(o, n) if e.get("replaceAll", e.get("replace_all")) else s.replace(o, n, 1)
    return s


def snapshot(u):
    """(path, content, kind) from one toolUseResult object, or None."""
    f = u.get("file")
    if isinstance(f, dict) and "content" in f and f.get("filePath"):
        if f.get("startLine", 1) == 1 and f.get("numLines", 0) >= f.get("totalLines", 1 << 30):
            return f["filePath"], f["content"], "read"
        return None
    p = u.get("filePath")
    if not p:
        return None
    if isinstance(u.get("originalFile"), str) and ("oldString" in u or "edits" in u):
        s = apply_edits(u["originalFile"], u.get("edits") or [u])
        return (p, s, "edit") if s is not None else None
    if u.get("type") in ("create", "update") and isinstance(u.get("content"), str):
        return p, u["content"], "write"
    return None


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("prefix", help="directory whose files to rebuild, e.g. ~/thoughts/agent")
    ap.add_argument("out", help="output directory (created; must be empty)")
    ap.add_argument("--projects", default="~/.claude/projects", help="transcript root (default %(default)s)")
    ap.add_argument("--exclude-session", action="append", default=[], help="skip transcripts whose path contains this id")
    a = ap.parse_args()

    prefix = os.path.realpath(os.path.expanduser(a.prefix)).rstrip("/") + "/"
    home = os.path.expanduser("~")
    needles = [prefix.rstrip("/")]
    if prefix.startswith(home + "/"):
        needles.append("~" + prefix[len(home):].rstrip("/"))
    out = os.path.expanduser(a.out)
    if os.path.exists(out) and os.listdir(out):
        sys.exit(f"vault-replay: {out} is not empty")
    files = glob.glob(os.path.join(os.path.expanduser(a.projects), "**", "*.jsonl"), recursive=True)
    files = [f for f in files if not any(x in f for x in a.exclude_session)]
    if not files:
        print(f"vault-replay: no transcripts under {a.projects}", file=sys.stderr)
        sys.exit(2)

    latest, bash, errors = {}, [], set()  # latest: rel -> (ts, content, kind, transcript)
    for f in files:
        with open(f, errors="replace") as fh:
            for line in fh:
                if not any(n in line for n in needles):
                    continue
                try:
                    r = json.loads(line)
                except ValueError:
                    continue
                ts = r.get("timestamp", "")
                c = (r.get("message") or {}).get("content")
                if isinstance(c, list):
                    for b in c:
                        if isinstance(b, dict) and b.get("type") == "tool_result" and b.get("is_error"):
                            errors.add(b.get("tool_use_id"))
                        if isinstance(b, dict) and b.get("type") == "tool_use" and b.get("name") == "Bash":
                            cmd = (b.get("input") or {}).get("command", "")
                            if any(n in cmd for n in needles) and WRITEISH.search(cmd):
                                bash.append((ts, b.get("id"), cmd, f))
                u = r.get("toolUseResult")
                if r.get("type") != "user" or not isinstance(u, dict):
                    continue
                snap = snapshot(u)
                if not snap or not snap[0].startswith(prefix):
                    continue
                rel = snap[0][len(prefix):]
                if rel not in latest or ts >= latest[rel][0]:
                    latest[rel] = (ts, snap[1], snap[2], f)

    for rel in sorted(latest):
        ts, content, kind, _ = latest[rel]
        p = os.path.join(out, rel)
        os.makedirs(os.path.dirname(p), exist_ok=True)
        with open(p, "w") as w:
            w.write(content)
        print(f"{kind:<6}", ts, rel)

    stale = 0
    for ts, i, cmd, f in sorted(bash, key=lambda x: x[0]):
        if i in errors:
            continue
        named = [rel for rel in latest if os.path.basename(rel) in cmd]
        if named and all(latest[rel][0] > ts for rel in named):
            continue
        stale += 1
        print("SHELL ", ts, "after snapshot of: " + ", ".join(named) if named else "names no known file", "|", cmd.replace("\n", " ")[:300], "|", f)
    sys.exit(1 if stale else 0)


if __name__ == "__main__":
    main()
