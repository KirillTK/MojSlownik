#!/usr/bin/env python3
"""Mechanical checks for the bundled word catalog (content conventions, not the schema;
scripts/check-catalog.sh validates the schema). Prints `error:` / `warn:` lines and a summary.

Usage: lint_catalog.py [--lang pl|de|en|ru|uk] [--dump LANG] [catalog dir]
Exit code 1 when there are errors.
"""
import argparse
import json
import os
import re
import sys

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "../../../.."))
DEFAULT_DIR = os.path.join(ROOT, "MojSlownik/Resources/Catalog")
FILES = {("terms", "pl"), ("terms", "de"), ("terms", "en"),
         ("glosses", "ru"), ("glosses", "uk"), ("glosses", "en")}
# English verbs that are listed without "to".
EN_BARE_VERBS = {"can", "must"}
RU_ONLY = set("ыэъёЫЭЪЁ")
UK_ONLY = set("іїєґІЇЄҐ")
LATIN = re.compile(r"[A-Za-zÀ-žẞß]")
CYRILLIC = re.compile(r"[А-яЁёІіЇїЄєҐґ]")


def load(directory, kind, lang):
    with open(os.path.join(directory, f"catalog-{kind}-{lang}.json"), encoding="utf-8") as h:
        return {e["id"]: e for e in json.load(h)["entries"]}


def words(text):
    return re.findall(r"[^\W\d_]+(?:'[^\W\d_]+)?", text.lower())


def stem_found(term, example):
    """True when some word of the term (minus articles/'to'/reflexive) appears, roughly
    inflected, in the example. Inflection makes this a heuristic, so misses are warnings."""
    skip = {"der", "die", "das", "to", "się", "sich", "a", "the", "w", "na"}
    ex = words(example)
    for alternative in re.split(r"\s*[/,]\s*|\s*\(.*?\)\s*", term):
        parts = words(alternative)
        for word in parts:
            if word in skip and len(parts) > 1:
                continue
            stem = word[:max(3, min(len(word) - 2, 5))] if len(word) > 3 else word
            if any(w.startswith(stem) for w in ex):
                return True
    return False


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("directory", nargs="?", default=DEFAULT_DIR)
    parser.add_argument("--lang", choices=["pl", "de", "en", "ru", "uk"])
    parser.add_argument("--dump", choices=["pl", "de", "en", "ru", "uk"])
    args = parser.parse_args()

    with open(os.path.join(args.directory, "catalog-concepts.json"), encoding="utf-8") as h:
        concepts = json.load(h)["concepts"]
    data = {key: load(args.directory, *key) for key in FILES}
    pivot = data[("terms", "en")]

    if args.dump:
        kind = "terms" if args.dump in ("pl", "de", "en") else "glosses"
        text = "term" if kind == "terms" else "gloss"
        for c in concepts:
            e = data[(kind, args.dump)].get(c["id"], {})
            print(f"{c['id']} | {c['topic']} | {e.get(text, '?')} | {e.get('example', '')}"
                  f" | {pivot.get(c['id'], {}).get('example', '')}")
        return 0

    errors, warnings = [], []

    def report(level, kind, lang, cid, message):
        if args.lang and args.lang != lang:
            return
        (errors if level == "error" else warnings).append(f"{level}: {kind}-{lang} {cid}: {message}")

    seen = {key: {} for key in FILES}
    for c in concepts:
        cid, pos = c["id"], c["pos"]
        for kind, lang in sorted(FILES):
            text_key = "term" if kind == "terms" else "gloss"
            e = data[(kind, lang)].get(cid)
            if e is None:
                report("error", kind, lang, cid, "missing entry")
                continue
            text, example = e[text_key], e.get("example", "")
            if not example:
                report("error", kind, lang, cid, "missing example")
                continue
            if not (example[0].isupper() or example[0].isdigit()) or example[-1] not in ".!?":
                report("error", kind, lang, cid, f"example must start uppercase and end with .!? ({example})")
            if len(example) > 70:
                report("warn", kind, lang, cid, f"long example ({len(example)} chars)")
            if lang in ("ru", "uk"):
                if LATIN.search(text + example):
                    report("error", kind, lang, cid, "Latin letters in Cyrillic text")
                bad = (UK_ONLY if lang == "ru" else RU_ONLY) & set(text + example)
                if bad:
                    report("error", kind, lang, cid, f"letters of the other language: {''.join(sorted(bad))}")
            elif CYRILLIC.search(text + example):
                report("error", kind, lang, cid, "Cyrillic letters in Latin text")
            if (kind, lang) == ("terms", "de") and pos == "noun" and not re.match(r"^(der|die|das) [A-ZÄÖÜ]", text):
                report("error", kind, lang, cid, f"German noun without article or capital ({text})")
            if lang == "en" and pos == "verb" and not text.startswith("to ") and text not in EN_BARE_VERBS:
                report("error", kind, lang, cid, f"English verb without 'to' ({text})")
            if (kind, lang) == ("glosses", "en"):
                term = pivot.get(cid, {})
                if term.get("term") != text or term.get("example") != example:
                    report("error", kind, lang, cid, "en gloss/example differ from terms-en")
            if kind == "terms" and not stem_found(text, example):
                report("warn", kind, lang, cid, f"term not found in example: {text} | {example}")
            normalized = text.lower()
            if normalized in seen[(kind, lang)]:
                report("warn", kind, lang, cid, f"same {text_key} as {seen[(kind, lang)][normalized]}: {text}")
            else:
                seen[(kind, lang)][normalized] = cid

    for line in errors + warnings:
        print(line)
    print(f"summary: {len(concepts)} concepts, {len(errors)} error(s), {len(warnings)} warning(s)")
    return 1 if errors else 0


if __name__ == "__main__":
    sys.exit(main())
