#!/usr/bin/env bash
# Pre-push checks for a ROCm Blogs post directory. Catches, before CI does, the
# four things that fail a first submission: tables the markdown linter rejects,
# a thumbnail that does not match the front matter, a leftover images
# placeholder, and a word list that was re-sorted instead of appended to.
#
# usage: healthcheck.sh <repo-root> <post-dir-relative-to-repo-root>
#   e.g. healthcheck.sh ./blogs-wt blogs/<CATEGORY_DIR>/<SLUG>
set -u
ROOT=${1:?repo root}; POST=${2:?post dir relative to repo root}
cd "$ROOT" || exit 2
README="$POST/README.md"
rc=0
say() { printf '%-44s %s\n' "$1" "$2"; }

[ -f "$README" ] || { echo "no README at $README"; exit 2; }

# 1. Table style: every pipe needs a space on both sides (markdownlint MD060).
bad=$(python3 - "$README" <<'EOF'
import re, sys
out = []
for i, l in enumerate(open(sys.argv[1], encoding="utf-8"), 1):
    l = l.rstrip("\n")
    if not l.startswith("|"):
        continue
    for m in re.finditer(r"\|", l):
        j = m.start()
        if (j > 0 and l[j - 1] != " ") or (j + 1 < len(l) and l[j + 1] != " "):
            out.append(i)
            break
print(",".join(str(x) for x in sorted(set(out))))
EOF
)
[ -z "$bad" ] && say "table pipe spacing" "ok" || { say "table pipe spacing" "FAIL lines $bad"; rc=1; }

# 2. Thumbnail named in the front matter exists under images/.
thumb=$(sed -n 's/^thumbnail:[[:space:]]*["'\'']\{0,1\}\([^"'\'']*\)["'\'']\{0,1\}[[:space:]]*$/\1/p' "$README" | head -1)
if [ -z "$thumb" ]; then
  say "thumbnail front matter" "FAIL not set"; rc=1
elif [ -f "$POST/images/$thumb" ]; then
  say "thumbnail $thumb" "ok"
else
  say "thumbnail $thumb" "FAIL missing under images/"; rc=1
fi

# 3. Every image the README references exists, and the placeholder is gone.
miss=0
for img in $(grep -o '](images/[^)]*)' "$README" | sed 's/](//; s/)$//' | sort -u); do
  [ -f "$POST/$img" ] || { say "referenced $img" "FAIL missing"; miss=1; rc=1; }
done
[ $miss -eq 0 ] && say "referenced images" "ok"
[ -f "$POST/images/README.md" ] && { say "images/README.md placeholder" "FAIL delete it"; rc=1; } \
  || say "images/README.md placeholder" "ok (absent)"

# 4. Word list touched by append only.
if git -C . rev-parse --git-dir >/dev/null 2>&1 && [ -f .wordlist.txt ]; then
  stat=$(git diff --numstat -- .wordlist.txt | awk '{print $1" "$2}')
  if [ -z "$stat" ]; then
    say "wordlist diff" "ok (unchanged)"
  else
    set -- $stat
    if [ "${2:-0}" -eq 0 ]; then say "wordlist diff" "ok (+$1 -0)"; else
      say "wordlist diff" "FAIL (+$1 -$2) — append, do not re-sort"; rc=1; fi
  fi
fi

# 5. Authors in the front matter have pages in the repo, when the layout has them.
if [ -d blogs/authors ]; then
  authors=$(sed -n 's/^author:[[:space:]]*"\(.*\)"[[:space:]]*$/\1/p' "$README" | head -1)
  IFS=',' read -ra arr <<< "$authors"
  amiss=0
  for a in "${arr[@]}"; do
    slug=$(echo "$a" | sed 's/^[[:space:]]*//; s/[[:space:]]*$//' | tr 'A-Z' 'a-z' | tr ' ' '-')
    [ -n "$slug" ] && { [ -f "blogs/authors/$slug.md" ] || { say "author page $slug" "WARN not found"; amiss=1; }; }
  done
  [ $amiss -eq 0 ] && say "author pages" "ok"
fi

echo
[ $rc -eq 0 ] && echo "healthcheck passed" || echo "healthcheck found problems"
exit $rc
