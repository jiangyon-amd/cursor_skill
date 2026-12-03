# Examples

## 1. First submission, from nothing to a green PR

```text
User: file our quantization post to ROCm Blogs
```

1. Read the intake issue template's own option lists, fill the form body with
   one `### Label` heading per field, file the issue.
2. Wait for the generated branch. Check it out with the HTTPS + gh credential
   helper clone, widening the refspec so a shallow clone can see it.
3. Copy `README.md`, the figures and the thumbnail into
   `blogs/<CATEGORY_DIR>/<SLUG>/`, delete the `images/` placeholder README.
4. Append the post's new spellings to `.wordlist.txt`.
5. Normalize table delimiter rows to `| --- | --- |`.
6. Push to the generated branch, wait about two minutes, read `gh pr checks`.
7. Expect: content checks green, legal check red.

## 2. A maintainer recreated your PR

```text
Maintainer: your PR was made from a different branch than the one your issue
generated, so we created PR <N> from the correct branch. I moved the README
over; please move your images.
```

This is routine, not a rebuke of your content. Do this:

```bash
git config remote.origin.fetch "+refs/heads/*:refs/remotes/origin/*"
git -c credential.helper='!gh auth git-credential' fetch --depth 20 \
  origin <ISSUE_BRANCH>:refs/remotes/origin/<ISSUE_BRANCH>
git checkout -B work origin/<ISSUE_BRANCH>

# diff their README against yours before adding anything
diff blogs/<CATEGORY_DIR>/<SLUG>/README.md <your-stripped-readme>
```

Expect the diff to show front-matter differences only — typically an
auto-filled `date` and a reordered field. Leave their formatting alone.

Then add what they did not transfer: the images, and the word-list entries.
Check the word list explicitly, because a missing entry turns the spelling
check red and it looks like your mistake:

```bash
for w in <your-words>; do grep -qx "$w" .wordlist.txt || echo "missing $w"; done
```

Finally, comment on the new PR saying what you pushed and why the word list
changed, so the maintainer is not surprised by a diff outside your directory.

## 3. The post waits on an unreleased product version

Say it in a PR comment rather than shipping placeholders silently:

```markdown
This post documents a feature in <PRODUCT> <VERSION>, which has not shipped.
Three things are tied to that release and I will update them here as soon as it
ships:

1. `date` in the front matter, currently auto-filled with the branch date.
2. The version string in the appendix, currently `<VERSION> (TBD)`.
3. Two links into the release branch and the documentation page, which 404
   until release.

Content is final, so technical and editorial review can start now. Let me know
if you would rather park this as a draft until the release.
```

## 4. Producing a clean Word copy for reviewers

```bash
# convert the stripped copy that goes in the PR, never the working draft
<your-converter> publish/<SLUG>/README.md post-review.docx

python3 - <<'EOF'
import re, zipfile
z = zipfile.ZipFile('post-review.docx')
text = re.sub('<[^>]+>', '', z.read('word/document.xml').decode())
markers = ['<internal path fragment>', '<internal commit prefix>', '<colleague name>']
print('leaked:', [m for m in markers if m in text] or 'none')
print('images:', len([n for n in z.namelist() if 'media' in n]))
EOF
```

If `leaked` is non-empty, your converter did not strip the comment block.
A common cause: it skips a leading comment only when nothing separates it from
the front matter, and a blank line in between stops the scan.
