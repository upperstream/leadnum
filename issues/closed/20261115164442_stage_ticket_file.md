---
id: 20261115164442
subject: stage_ticket_file
status: closed
---

# Stage ticket file and issue list when created and closed

Stage newly opened ticket file and the root issue list file.
Stage updated root issue file when a ticket is closed.

## Decisions

Opening a ticket requires Git.  Keep version-control operations behind
replaceable functions so that another backend can be added later.
Configuration and other version-control backends are out of scope.

On close, stage the updated issue list as well as the existing ticket
rename.  Preserve the previously staged ticket contents; leave closed
metadata and other worktree-only ticket edits unstaged.

If automatic staging fails, roll back the operation and restore its
previous staging state.  Preserve unrelated staged changes.

## Implementation and verification

Opening now stages the new ticket and issue list.  Closing stages the
rename and updated list, retaining the original staged ticket contents.
Both operations prepare staging in a private Git index and keep
rollback available until the final index publication succeeds.

The ticket integration suite passes all 149 cases under `sh`, `dash`
and `bash`.  Syntax checks, ShellCheck and whitespace checks pass.
Independent disposable-fixture checks also cover linked worktrees,
subdirectories, split indexes and retained recovery files when rollback
cannot finish.

The licensing suite has the same 18 failures as the committed baseline;
there are no new licensing failures.  The implementation resolves this
ticket.
