#!/usr/bin/env python3
"""Applies a reviewed fix list to the catalog JSON files, all or nothing.

Usage: apply_fixes.py <fixes.json> [catalog dir]
Each fix: {"file": "pl|de|en|ru|uk", "kind": "terms|glosses" (optional), "id": "...",
           "field": "term|gloss|example", "old": "...", "new": "...", ...}
`old` must equal the current text, so a stale list is refused. Concept ids are never changed.
"""
import json
import os
import sys

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "../../../.."))
DEFAULT_DIR = os.path.join(ROOT, "MojSlownik/Resources/Catalog")


def main():
    if len(sys.argv) < 2:
        print(__doc__)
        return 2
    directory = sys.argv[2] if len(sys.argv) > 2 else DEFAULT_DIR
    with open(sys.argv[1], encoding="utf-8") as h:
        fixes = json.load(h)

    files, problems = {}, []
    for n, fix in enumerate(fixes):
        lang = fix["file"]
        kind = fix.get("kind") or ("terms" if lang in ("pl", "de", "en") else "glosses")
        allowed = {"terms": {"term", "example"}, "glosses": {"gloss", "example"}}[kind]
        if fix["field"] not in allowed:
            problems.append(f"#{n} {fix['id']}: field {fix['field']!r} not in {sorted(allowed)}")
            continue
        name = f"catalog-{kind}-{lang}.json"
        if name not in files:
            with open(os.path.join(directory, name), encoding="utf-8") as h:
                files[name] = json.load(h)
        entry = next((e for e in files[name]["entries"] if e["id"] == fix["id"]), None)
        if entry is None:
            problems.append(f"#{n} {name} {fix['id']}: no such entry")
        elif entry.get(fix["field"]) != fix["old"]:
            problems.append(f"#{n} {name} {fix['id']}.{fix['field']}: is {entry.get(fix['field'])!r}, "
                            f"fix expects {fix['old']!r}")
        elif not fix["new"].strip() or fix["new"] != fix["new"].strip():
            problems.append(f"#{n} {name} {fix['id']}: new text empty or padded")
        else:
            entry[fix["field"]] = fix["new"]

    if problems:
        print("\n".join(f"refused: {p}" for p in problems))
        print("nothing written")
        return 1
    for name, data in files.items():
        with open(os.path.join(directory, name), "w", encoding="utf-8") as h:
            json.dump(data, h, ensure_ascii=False, indent=2)
            h.write("\n")
    print(f"applied {len(fixes)} fix(es) to {len(files)} file(s)")
    return 0


if __name__ == "__main__":
    sys.exit(main())
