#!/usr/bin/env python3
"""Rename a Codex conversation thread by updating the same places Codex's own rename does.

Verified layout (Codex VS Code extension): <codex-dir>/state_5.sqlite table `threads`
(columns `title` and `name`) and an append-only <codex-dir>/session_index.jsonl whose
last line per id wins. Dry run by default; --apply writes (after a backup).
"""
import argparse
import datetime as dt
import json
import os
import shutil
import sqlite3
import sys


def fail(msg):
    print(f"ERROR: {msg}", file=sys.stderr)
    sys.exit(1)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--name", required=True)
    ap.add_argument("--id", default=os.environ.get("CODEX_THREAD_ID", ""))
    ap.add_argument("--codex-dir", default=os.path.expanduser("~/.codex"))
    ap.add_argument("--apply", action="store_true", help="write changes (default: dry run)")
    ap.add_argument("--force", action="store_true", help="rename even if the thread already has a name")
    a = ap.parse_args()

    name = a.name.strip()
    if not name or "\n" in name or "\r" in name or len(name) > 200:
        fail("name must be a non-empty single line of at most 200 characters")
    if not a.id:
        fail("no thread id: pass --id or run where CODEX_THREAD_ID is set")

    db = os.path.join(a.codex_dir, "state_5.sqlite")
    idx = os.path.join(a.codex_dir, "session_index.jsonl")
    if not os.path.exists(db) or not os.path.exists(idx):
        fail(f"state_5.sqlite or session_index.jsonl not found in {a.codex_dir}")

    # rw even for the dry run: a read-only open of a WAL database cannot create its -shm file.
    # The dry run executes SELECTs only.
    con = sqlite3.connect(f"file:{db}?mode=rw", uri=True, timeout=10)
    row = con.execute("select title, name, archived from threads where id=?", (a.id,)).fetchone()
    if row is None:
        fail(f"thread {a.id} not found in threads")
    title, cur_name, archived = row
    print(f"thread {a.id}\n  title: {title!r}\n  name:  {cur_name!r}\n  new:   {name!r}")
    if cur_name and not a.force:
        fail("thread already has a name; refusing to rename (use --force only if the user asked)")

    if not a.apply:
        print("DRY RUN: nothing written. Re-run with --apply to write.")
        return

    stamp = dt.datetime.now().strftime("%Y%m%d-%H%M%S")
    bdir = os.path.join(a.codex_dir, "rename-backups", stamp)
    os.makedirs(bdir)
    bcon = sqlite3.connect(os.path.join(bdir, "state_5.sqlite"))
    con.backup(bcon)  # consistent copy even with WAL
    bcon.close()
    shutil.copy2(idx, os.path.join(bdir, "session_index.jsonl"))
    print(f"backup: {bdir}")

    with con:
        cur = con.execute("update threads set title=?, name=? where id=?", (name, name, a.id))
        if cur.rowcount != 1:
            fail("database update did not affect exactly one row")
    entry = {"id": a.id, "thread_name": name,
             "updated_at": dt.datetime.now(dt.timezone.utc).strftime("%Y-%m-%dT%H:%M:%S.%fZ")}
    with open(idx, "rb+") as f:
        f.seek(0, os.SEEK_END)
        if f.tell() > 0:
            f.seek(-1, os.SEEK_END)
            needs_nl = f.read(1) != b"\n"
        else:
            needs_nl = False
        f.seek(0, os.SEEK_END)
        f.write((b"\n" if needs_nl else b"") + (json.dumps(entry, ensure_ascii=False, separators=(",", ":")) + "\n").encode())

    chk = con.execute("select title, name from threads where id=?", (a.id,)).fetchone()
    last = [json.loads(l) for l in open(idx, encoding="utf-8") if a.id in l][-1]
    ok = chk == (name, name) and last["thread_name"] == name
    print("VERIFIED" if ok else "VERIFY FAILED", chk, last["thread_name"])
    print("Reload the Codex window / restart the extension host to see the new name.")
    sys.exit(0 if ok else 1)


if __name__ == "__main__":
    main()
