#!/usr/bin/env bash
# Self-test of scripts/check-catalog.sh: the real catalog passes, and one mutation per error class
# makes it fail.
set -euo pipefail

repo="$(cd "$(dirname "$0")/.." && pwd)"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT

fresh() {
  rm -rf "$work/c"
  cp -R "$repo/MojSlownik/Resources/Catalog" "$work/c"
}

fresh
"$repo/scripts/check-catalog.sh" "$work/c" >/dev/null || { echo "FAIL: the untouched catalog was rejected"; exit 1; }

failures=0
# mutate <name> <python statement using d(file) / save(file, obj) / raw(file, text)>
mutate() {
  fresh
  python3 -I - "$work/c" "$2" <<'PY'
import json, sys
base, code = sys.argv[1], sys.argv[2]
def d(name): return json.load(open(f"{base}/{name}", encoding="utf-8"))
def save(name, obj): json.dump(obj, open(f"{base}/{name}", "w", encoding="utf-8"), ensure_ascii=False)
def raw(name, text): open(f"{base}/{name}", "w", encoding="utf-8").write(text)
exec(code)
PY
  if "$repo/scripts/check-catalog.sh" "$work/c" >/dev/null 2>&1; then
    echo "FAIL: not rejected: $1"
    failures=$((failures + 1))
  fi
}

mutate "invalid JSON" 'raw("catalog-terms-pl.json", "{ nope")'
mutate "duplicate JSON key" 'raw("catalog-concepts.json", "{\"version\":1,\"version\":1,\"concepts\":[]}")'
mutate "unknown key" 'o=d("catalog-concepts.json"); o["concepts"][0]["extra"]=1; save("catalog-concepts.json", o)'
mutate "missing key" 'o=d("catalog-concepts.json"); del o["concepts"][0]["pos"]; save("catalog-concepts.json", o)'
mutate "version" 'o=d("catalog-terms-pl.json"); o["version"]=2; save("catalog-terms-pl.json", o)'
mutate "language mismatch" 'o=d("catalog-terms-pl.json"); o["language"]="de"; save("catalog-terms-pl.json", o)'
mutate "bad id" 'o=d("catalog-concepts.json"); o["concepts"][0]["id"]="Bad Id"; save("catalog-concepts.json", o)'
mutate "duplicate id" 'o=d("catalog-terms-pl.json"); o["entries"].append(o["entries"][0]); save("catalog-terms-pl.json", o)'
mutate "orphan entry" 'o=d("catalog-glosses-ru.json"); o["entries"][0]["id"]="ghost.noun"; save("catalog-glosses-ru.json", o)'
mutate "bad level" 'o=d("catalog-concepts.json"); o["concepts"][0]["level"]="C2"; save("catalog-concepts.json", o)'
mutate "bad topic" 'o=d("catalog-concepts.json"); o["concepts"][0]["topic"]="sport"; save("catalog-concepts.json", o)'
mutate "bad pos" 'o=d("catalog-concepts.json"); o["concepts"][0]["pos"]="thing"; save("catalog-concepts.json", o)'
mutate "bad rank" 'o=d("catalog-concepts.json"); o["concepts"][0]["rank"]=0; save("catalog-concepts.json", o)'
mutate "float rank" 'o=d("catalog-concepts.json"); o["concepts"][0]["rank"]=1.5; save("catalog-concepts.json", o)'
mutate "blank term" 'o=d("catalog-terms-pl.json"); o["entries"][0]["term"]="   "; save("catalog-terms-pl.json", o)'
mutate "long gloss" 'o=d("catalog-glosses-ru.json"); o["entries"][0]["gloss"]="x"*501; save("catalog-glosses-ru.json", o)'
mutate "empty example" 'o=d("catalog-terms-pl.json"); o["entries"][0]["example"]=""; save("catalog-terms-pl.json", o)'
mutate "unknown language file" 'save("catalog-terms-fr.json", {"version":1,"language":"fr","entries":[]})'

if [ "$failures" -ne 0 ]; then
  echo "$failures mutation(s) were not detected"
  exit 1
fi
echo "check-catalog self-test: all mutations rejected"
