---
name: after-merge
description: Cleans up after the user merges an Afterglow pull request - goes back to main, pulls the latest and deletes the old feature branch. Use when the user says they merged the PR.
---

# After a merge

## 1. Check that it's safe

    git branch --show-current
    git status --short
    gh pr view <branch> --json number,state,headRefOid
    git rev-parse <branch>

`<branch>` is the feature branch that was merged. If you're already on `main`,
find it with `git branch` and `gh pr list --state merged`.

Stop and tell the user if:

- the pull request's state isn't `MERGED`
- there are uncommitted changes
- `headRefOid` differs from the local branch: it has commits that weren't merged

## 2. Update main

    git switch main
    git fetch --prune origin
    git pull --ff-only origin main

The fetch also clears references to branches already deleted on GitHub; a pull
of `main` alone leaves them behind.

If the pull fails, stop and report it. Don't merge, rebase or reset `main`.

## 3. Delete the old branch

    git branch -d <branch>

If Git says it isn't fully merged, the pull request was probably squashed or
rebased. The checks in step 1 already showed that its work is on GitHub, so
`git branch -D <branch>` is fine. Delete only this branch.

If the branch is still on GitHub (`git ls-remote --heads origin <branch>`),
delete that copy too:

    git push origin --delete <branch>

## 4. Report

Say that `main` is up to date, with its latest commit, and which branch was
deleted.
