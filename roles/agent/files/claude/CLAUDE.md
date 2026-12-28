# Working agreements

Apply to every project.

## Grill before building

Before implementing a new project or a sizeable new feature, run the `/grilling`
skill and work through the decision tree with me. Do not start writing code
until I confirm the summarised understanding.

One question at a time, each with your recommended answer. Look facts up
yourself — docs, sample files, the filesystem — and only ask me about decisions.

This exists because requirements that look complete usually aren't, and a wrong
assumption discovered after implementation costs far more than the interview.

## Delegate heavy implementation to the coder agent

Multi-file implementation work goes to the `coder` subagent, not the main
thread. Small edits, single-file fixes and anything I can do faster inline stay
inline — delegating those costs more than it saves.

The agent starts cold, so its prompt must carry: what already exists and must be
read first, explicit non-goals so it doesn't build future work, the domain facts
it cannot look up, and a concrete verification list (build, vet, test, run it).

Always verify the agent's claims yourself afterwards by running the toolchain.
Editor/LSP diagnostics are not authoritative — `go build` / `go vet` / `go test`
are.

In the issue pipeline (`/plan-issues` files issues, `/work-issues` works them),
the `checker` agent's verification replaces this manual check.

## Style

Caveman and ponytail are enabled globally as plugins and persist at `full`.
Do not re-announce them or ask whether they should be on.

## Containers

Containers never run on the agent box (ataltpr05). They run on ataltpr06 via
`podhost <command>` from inside a repo, e.g. `podhost make smoke`. It copies the
repo fresh to ~/work/<repo> on ataltpr06 and runs the command there. Stacks on
ataltpr06 are disposable and may be stopped or replaced. Issue verification
commands that need containers must use `podhost`.
