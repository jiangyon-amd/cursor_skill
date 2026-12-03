---
name: rocm-blogs-submission
description: Submit a technical post to the ROCm Blogs repository and get it through CI and review. Use when preparing, filing or fixing a ROCm Blogs post, when the blog CI fails on spelling or markdownlint, when a Word copy is needed for reviewers, or when a maintainer asks you to move work onto a different branch.
---

# ROCm Blogs Submission

## Purpose

Take a finished post from a local draft to an open, green pull request in the
ROCm Blogs repository, without the rework that the repository's conventions
cause on a first attempt.

The preferred end state is:

- the post lives on **the branch the intake issue generated**, not one you made
- every file the post needs is on that branch: README, images, spelling entries
- every content CI check is green, and the only red one is the legal gate,
  which is supposed to block the merge until a human ticks it
- reviewers have a clean Word copy that contains none of your internal notes

## When to Use

- you are filing a new ROCm Blogs post, or were asked to
- the blog CI fails on `Spelling Check` or `Markdown Lint`
- a maintainer closed your PR and opened a new one "from the correct branch"
- images show as broken in the rendered preview
- someone asks for a Word or PDF copy of the post for review
- the post documents a feature in an unreleased product version

## Placeholders Used In This Skill

| Placeholder | Meaning | Where to get it |
| --- | --- | --- |
| `<BLOGS_REPO>` | The ROCm Blogs repository, `<org>/<repo>` | Your team's blog onboarding doc |
| `<BASE_BRANCH>` | The branch PRs target | `gh repo view <BLOGS_REPO> --json defaultBranchRef` |
| `<ISSUE_BRANCH>` | The branch the intake issue generated | Named in the issue or the maintainer's PR; usually `<your-id>-<issue-number>` |
| `<CATEGORY_DIR>` | Top-level category directory under `blogs/` | `gh api repos/<BLOGS_REPO>/contents/blogs --jq '.[].name'` |
| `<SLUG>` | Your post's directory name | The "File Path Name" you gave in the intake issue |

## Non-Negotiable Rules

1. **Never open the PR from a branch you invented.** The intake issue generates
   a branch that carries the post template and your personalized metadata.
   A PR from any other branch gets closed and recreated by a maintainer.
2. **The maintainer moves the README only.** Images, the thumbnail and the
   spelling-list entries are yours to push, even after they recreate the PR.
   Nothing is broken; that is the division of labour.
3. **Never generate the reviewer's Word copy from your working draft.** Working
   drafts carry internal comments. Generate it from the stripped copy that goes
   in the PR, then grep the result for your internal markers before sending it.
4. **Append to the spelling list; never re-sort it.** These lists are not sorted
   and re-sorting turns a ten-line diff into thousands.
5. **Do not tick the legal checkboxes yourself.** They gate the merge, and the
   author or owner ticks them after the real review.
6. **Never rename the intake issue once the branch exists.** Renaming re-runs
   the branch generator, which rewrites the post back to the template: body
   gone, images gone, thumbnail field emptied, word list reverted. Change the
   title in the post's front matter, its `h1` and the PR title, and leave the
   issue alone.

## Instructions

### 1. File the intake issue, and let it make the branch

The repository has an issue form for new posts. Fill it from the template's own
option lists, because the dropdowns reject anything else:

```bash
gh api repos/<BLOGS_REPO>/contents/.github/ISSUE_TEMPLATE/blog-create.yml \
  --jq .content | base64 -d > /tmp/blog-create.yml
python3 - <<'EOF'
import yaml
for b in yaml.safe_load(open('/tmp/blog-create.yml'))['body']:
    a = b.get('attributes', {})
    if 'label' not in a:
        continue
    print(b['type'], '|', a['label'], '| multiple:', a.get('multiple', False))
    if 'options' in a:
        print('   ', a['options'])
EOF
```

Some dropdowns accept several values and some accept one; the template says
which. File the issue with a body formatted the way GitHub renders a form
submission, one `### Label` heading per field:

```bash
gh issue create -R <BLOGS_REPO> --title "[New Post] <your title>" \
  --body-file issue_body.md --label "Blog Creation"
```

Then **wait for the branch**. Note its name; that is `<ISSUE_BRANCH>`.

### 2. Clone and check out that branch

SSH may not be authorized for this repository even when `gh auth status` looks
healthy. Clone over HTTPS with gh as the credential helper:

```bash
git -c credential.helper='!gh auth git-credential' \
  clone --depth 20 --branch <BASE_BRANCH> https://github.com/<BLOGS_REPO>.git blogs-wt
cd blogs-wt
```

A shallow single-branch clone cannot see other branches. Widen the refspec
before fetching `<ISSUE_BRANCH>`:

```bash
git config remote.origin.fetch "+refs/heads/*:refs/remotes/origin/*"
git -c credential.helper='!gh auth git-credential' fetch --depth 20 \
  origin <ISSUE_BRANCH>:refs/remotes/origin/<ISSUE_BRANCH>
git checkout -B work origin/<ISSUE_BRANCH>
```

### 3. Put the post in place

```text
blogs/<CATEGORY_DIR>/<SLUG>/
├── README.md
└── images/
    ├── <figures>.png
    └── <thumbnail>.jpg
```

- The README's front matter names the thumbnail; the file must exist under
  `images/` with exactly that name.
- `images/` ships with a placeholder README telling you to delete it. Delete it.
- Every author named in the front matter needs an author page already in the
  repository under `blogs/authors/`. Check before you file, not after:

```bash
for a in <author-slugs>; do
  test -f blogs/authors/$a.md && echo "ok $a" || echo "MISSING $a"
done
```

### 4. Add spelling entries without wrecking the diff

The spelling check runs over your post only, but reads the repository-wide
word list. Append; do not merge in sorted order:

```bash
python3 - <<'EOF'
add = [w.strip() for w in open('wordlist_additions.txt') if w.strip()]
lines = open('.wordlist.txt').read().rstrip('\n').split('\n')
have = set(lines)
new = [w for w in add if w not in have]
open('.wordlist.txt', 'w').write('\n'.join(lines + new) + '\n')
print('appended:', new)
EOF
git diff --stat .wordlist.txt   # expect one line per new word, nothing else
```

Words the checker flags are not only jargon. Ordinary plurals and possessives
of technical terms get flagged too, so read the failing job's output rather
than guessing the list up front.

### 5. Satisfy the markdown linter before you push

The linter enforces a consistent table style. Pipes need a space on **both**
sides, including the delimiter row, so `|---|---|` fails and `| --- | --- |`
passes. Fix it in your source, then regenerate whatever you derive from it:

```bash
python3 - <<'EOF'
import re
p = 'README.md'
s = open(p, encoding='utf-8').read()
fix = lambda m: '| ' + ' | '.join(c.strip() for c in m.group(0).strip().strip('|').split('|')) + ' |'
open(p, 'w', encoding='utf-8').write(re.sub(r'^\|(?:\s*:?-{2,}:?\s*\|)+\s*$', fix, s, flags=re.M))
EOF
```

Check that no table cell is left tight against a pipe:

```bash
python3 - <<'EOF'
import re
bad = []
for i, l in enumerate(open('README.md'), 1):
    l = l.rstrip('\n')
    if not l.startswith('|'):
        continue
    for m in re.finditer(r'\|', l):
        j = m.start()
        if (j > 0 and l[j-1] != ' ') or (j + 1 < len(l) and l[j+1] != ' '):
            bad.append(i)
print('offending lines:', sorted(set(bad)) or 'none')
EOF
```

### 6. Push and watch CI

```bash
git add -A && git commit -m "<message>"
git -c credential.helper='!gh auth git-credential' push origin HEAD:<ISSUE_BRANCH>
sleep 120 && gh pr checks <PR> -R <BLOGS_REPO>
```

Expect every content check to pass and the legal-review check to fail. That one
failing is the correct state until the review is done.

### 7. Produce the reviewer's Word copy

Convert the **stripped** README that goes in the PR, not your working draft,
then prove it is clean:

```bash
python3 - <<'EOF'
import re, zipfile
text = re.sub('<[^>]+>', '',
              zipfile.ZipFile('post-review.docx').read('word/document.xml').decode())
markers = ['<your internal path fragments>', '<internal ticket prefix>', '<colleague names>']
print('leaked:', [m for m in markers if m in text] or 'none')
print('embedded images:',
      len([n for n in zipfile.ZipFile('post-review.docx').namelist() if 'media' in n]))
EOF
```

A converter that strips a leading licence comment may stop at the first blank
line and leave everything after it in the document. Check the output; do not
trust the converter.

## Posts That Wait On A Product Release

If the post documents an unreleased version, say so in the PR instead of
quietly shipping placeholders. Typical items to list and to revisit at release:

- the `date` field, which the template auto-fills with the day the branch was
  made and which must become the real publication date
- a version string in the setup or appendix section
- links into a release branch or a documentation page that 404 until release

Keep the PR open for technical and editorial review, and ask the maintainers how
they prefer to park a post that waits on a release. Do not let it merge with a
date earlier than the release it describes.

## Common Failure Modes

| Symptom | Cause | Fix |
| --- | --- | --- |
| Maintainer closes your PR and opens a new one | PR came from a branch you created | Move your files onto `<ISSUE_BRANCH>` and continue there |
| New PR has the README but no figures | Maintainers transfer the README only, by design | Push images and the spelling entries yourself |
| `Spelling Check` fails | New terms, plurals or possessives missing from the word list | Read the job output for the exact words, append them |
| Word-list diff is thousands of lines | You re-sorted an unsorted list | Reset the file and append instead |
| `Markdown Lint` fails with a table-style rule | `\|---\|---\|` delimiter rows | Rewrite as `\| --- \| --- \|`, both sides spaced |
| Rendered preview shows broken images | Thumbnail name in the front matter does not match the file, or the placeholder README is still there | Match the names, delete the placeholder |
| Legal check fails | Checkboxes unticked | Correct until the review is done; leave them |
| Post reverts to the template, images vanish | The intake issue was renamed, re-running the branch generator | Restore the body, images and word list from your local branch; keep the regenerated front matter but put the thumbnail name back |
| `git clone` over SSH is refused | SSH not authorized for this repository | Clone over HTTPS with the gh credential helper |
| `fetch origin <branch>` says "not a commit" | Shallow single-branch clone | Widen `remote.origin.fetch`, then fetch the branch explicitly |
| Reviewer sees internal notes in the Word copy | Converted from the working draft | Convert the stripped copy and grep the result |

## Validation Checklist

- [ ] PR head is `<ISSUE_BRANCH>`, not a branch you invented
- [ ] The intake issue has not been renamed since the branch was generated
- [ ] `blogs/<CATEGORY_DIR>/<SLUG>/` holds the README, every figure and the thumbnail
- [ ] `images/` placeholder README deleted
- [ ] Every front-matter author has a page under `blogs/authors/`
- [ ] Word-list diff is one line per added word
- [ ] No table cell sits tight against a pipe
- [ ] All content checks green; only the legal check red
- [ ] Word copy converts from the stripped README, greps clean, embeds the figures
- [ ] Release-gated items listed in a PR comment, with an owner
