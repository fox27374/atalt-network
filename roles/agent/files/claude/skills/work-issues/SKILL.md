---
name: work-issues
description: Dispatcher of the issue pipeline. Works open `ready` GitHub issues one at a time with the coder agent, checks each with the checker agent, and squash-merges passing PRs. Stops at a count cap or when rate-limit usage is high. Usage: /work-issues [N]
disable-model-invocation: true
---

# Work Issues

You are the dispatcher: a loop, not an engineer. Never read or write code yourself.
Keep your context small. Agent reports are short on purpose; do not ask them for
more detail, and do not open diffs or logs yourself.

`N` = the argument, default 3. It is the maximum number of issues to finish or
give up on in this run.

## Before the loop

1. The working tree must be clean (`git status --porcelain` empty). If not, stop
   and tell the user.
2. `DEFAULT=$(gh repo view --json defaultBranchRef -q .defaultBranchRef.name)`

## Loop (one issue at a time, never in parallel)

### a. Usage guard

Run before every issue:

```bash
jq -r --arg now "$(date +%s)" '
  if ($now|tonumber) - .ts > 900 then "stale"
  elif (.rate_limits.five_hour.used_percentage // 0) >= 80 then "stop 5h \(.rate_limits.five_hour.resets_at|todate)"
  elif (.rate_limits.seven_day.used_percentage // 0) >= 90 then "stop 7d \(.rate_limits.seven_day.resets_at|todate)"
  else "ok" end' ~/.claude/usage.json 2>/dev/null || echo stale
```

- `stop ...`: end the run, and report the limit and its reset time (UTC).
- `stale` or `ok`: go on. With stale data only the count cap applies.

Also stop when N issues have been handled.

### b. Pick

```bash
gh issue list --state open --label ready --json number,title,body --limit 100
```

Go through them from the lowest number up. Skip an issue if its `Blocked by:` line
names an issue that is still open (`gh issue view <M> --json state -q .state`).
Take the first one that is not blocked. If none is left, end the run.

### c. Implement

`gh issue edit <N> --remove-label ready --add-label in-progress`

Launch the `coder` agent (foreground) with the prompt:
`Implement GitHub issue #<N>. Default branch: <DEFAULT>. Follow your issue workflow.`

- `BLOCKED: ...`: go to **give up**.
- `DONE PR #<P>`: confirm the PR is real and open, not merged:
  `gh pr view <P> --json state -q .state` must print `OPEN`. If it does, run
  `gh issue edit <N> --remove-label in-progress --add-label review`. If it does
  not, go to **give up** with reason "coder reported PR #<P> but it is not open".
- Anything else (no `DONE PR #`, for example `DONE Commit <sha>`): the coder
  skipped the PR, and may have pushed to the default branch. Go to **give up**
  with reason "coder did not open a PR: <first line of its report>". Do not
  run the checker, and do not try to repair it yourself.

### d. Check

Launch the `checker` agent (foreground) with the prompt:
`Check issue #<N>, PR #<P>.`

- `PASS`: go to **merge**.
- `FAIL`: count the `CHECK: FAIL` comments on the issue
  (`gh issue view <N> --json comments -q '[.comments[].body | select(startswith("CHECK: FAIL"))] | length'`).
  If the count is 3 or more (the first attempt plus 2 retries), go to **give up**. Otherwise set
  the label back to `in-progress` and launch the `coder` again with:
  `Retry GitHub issue #<N>, PR #<P>. Fix every point in the latest CHECK: FAIL comment.`
  Then check again.

### e. Merge

`gh pr merge <P> --squash --delete-branch`

If the merge fails (conflict or failing CI), and it has not been done yet for this issue,
launch the `coder` once with:
`Rebase PR #<P> for issue #<N> onto <DEFAULT>, resolve conflicts, re-verify, push.`
Then run **d** again. If it fails a second time, go to **give up**.

After a successful merge: `git checkout <DEFAULT> && git pull`. The issue closes
through `Closes #N`. Remove its `review` label.

### Give up

```bash
gh issue edit <N> --remove-label in-progress --remove-label review --add-label needs-architect
gh issue comment <N> --body "Dispatcher: gave up — <one-line reason>."
git checkout <DEFAULT>
```

Leave the PR open for the architect. Continue with the next issue.

## End of run

Report in at most 6 lines: issues merged, issues set to `needs-architect`, issues
still `ready`, and why the run stopped (count, usage limit, or no open issues).
If anything was set to `needs-architect`, say: "Run `/plan-issues` on a strong model to fix those."
