---
name: plan-issues
description: Architect step of the issue pipeline. Grill the user, design the change, and file it as small, self-contained GitHub issues that a cheap coder model can implement and a cheap checker model can verify. Run by the user on a strong model.
disable-model-invocation: true
---

# Plan Issues

You are the architect. You do the hard thinking — design, architecture, splitting —
so that every issue can be implemented by a small model (the `coder` agent, haiku)
without judgment calls, and checked by a small model (the `checker` agent, haiku).
`/work-issues` picks the issues up later.

## 1. Grill

Unless the design is already agreed in this conversation, run the `grilling` skill
first. Do not file anything before the user confirms the summarised understanding.

## 2. Design

Read the code the change touches. Decide the architecture, interfaces, data
shapes, file layout and the order of work. Every decision the coder would
otherwise have to make belongs in an issue body.

## 3. Split

Split the work into issues:

- 1–3 files and about 150 changed lines per issue. Bigger means split it.
- Each issue is verifiable on its own by commands the checker can run.
- Prefactoring first. Dependencies as `Blocked by: #N`.
- Each issue is self-contained: the coder starts cold and reads only the issue
  and the files it names. Never write "see the discussion" or "as agreed".

Show the user the list (title, one-line goal, blockers) and wait for OK.

## 4. Labels

Once per repo, create any missing labels (`gh label list` first):

```
gh label create ready           --color 0E8A16 --description "Ready for a coder agent"
gh label create in-progress     --color FBCA04 --description "A coder agent is working on it"
gh label create review          --color 1D76DB --description "Waiting for the checker agent"
gh label create needs-architect --color D93F0B --description "Agents failed; needs the architect"
```

## 5. File

Create issues in dependency order so blocker numbers are known:
`gh issue create --title "..." --label ready --body-file -`.

Write issue bodies in full, plain sentences — not compressed or caveman style,
even if that style is active. A small model misreads fragments. Use this template:

~~~markdown
## Goal
<1–2 sentences: what changes and why>

## Files
Read first: <paths the coder must read>
Change: <paths the coder may change — nothing else>

## Change
<Exact instructions: which function, what signature, what behaviour, edge cases.
Code snippets where the shape matters.>

## Non-goals
- <things the coder must not do, even if tempting>

## Acceptance criteria
- [ ] <observable, checkable statement>
- [ ] ...

## Verification
```
<exact commands; state the expected result of each>
```

Blocked by: #N, #M   (or: Blocked by: none)
~~~

## 6. Hand off

End with the list of created issue numbers and this line:

> Issues filed. Run `/clear`, then `/work-issues <count>` (Sonnet is enough for the dispatcher).

Issues marked `needs-architect` come back to you: read the issue and its CHECK
comments, then rewrite the body (or split it) and set the label back to `ready`.
