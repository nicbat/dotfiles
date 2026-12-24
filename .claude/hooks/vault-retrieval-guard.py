#!/usr/bin/env python3
"""PreToolUse guard for the vault-retrieval agent: an allowlist of readable paths.

Everything not listed is blocked, including all of Calendar/ (daily, weekly and
monthly notes), the vault root as a search path, and the older vaults.
Exit 0 = no objection, exit 2 = block. Any error blocks.
"""
import json
import os
import sys

VAULT = os.path.realpath(os.path.expanduser("~/Documents/A New Vault"))
FOLDERS = ("Notes", "MOCs", "Bases", "Extras")


def block(why):
    print(f"Blocked: {why} Allowed: {', '.join(FOLDERS)} inside {VAULT}, "
          "or a file directly in the vault root.", file=sys.stderr)
    sys.exit(2)


def main():
    data = json.load(sys.stdin)
    tool, args = data["tool_name"], data["tool_input"]
    if tool not in ("Read", "Grep", "Glob"):
        block(f"{tool} is not available to this agent.")
    raw = args.get("file_path" if tool == "Read" else "path")
    if not raw:
        block(f"{tool} needs an explicit path.")
    if tool == "Glob":
        pattern = args.get("pattern", "")
        if pattern.startswith(("/", "~")) or ".." in pattern:
            block("Glob patterns must be relative, without '..'.")
    path = os.path.realpath(os.path.join(data.get("cwd") or "/", os.path.expanduser(raw)))
    if any(path == os.path.join(VAULT, f) or path.startswith(os.path.join(VAULT, f) + os.sep)
           for f in FOLDERS):
        return
    if os.path.dirname(path) == VAULT and os.path.isfile(path):
        return
    block("that path is off limits.")


try:
    main()
except Exception as e:
    block(f"guard error ({type(e).__name__}).")
