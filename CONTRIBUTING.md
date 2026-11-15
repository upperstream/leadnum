# Contributing to leadnum

## Issues live in the repository

This project tracks issues as Markdown files in Git, rather than in
GitHub Issues.  Create and update repository tickets using the workflow
below.  Ticket changes are reviewed and shared as repository changes,
not as a separate GitHub issue thread.

* `ISSUES.md` lists open tickets and links to their files.
* `issues/open/` contains tickets whose status is `open`.
* `issues/closed/` holds resolved tickets whose status is `closed`.

Refer to a ticket by its full 14-digit ID or repository pathname.
GitHub issue numbers and closing keywords do not manage these files.

## Find or create a ticket

Check the [open ticket list](ISSUES.md) and existing closed tickets
before creating a duplicate.  To open a ticket, run this command from
the repository root:

    tools/issue.sh open describe_problem

The short subject is used in the filename.  It must be non-empty and
contain only ASCII letters, digits, underscores or hyphens.  Enter a
full, human-readable title at the first prompt, then enter the details.
End the details with EOF (Ctrl-d on Unix-like terminals).  EOF at the
title prompt or Ctrl-c cancels creation.

Alternatively, write the ticket in an editor:

    EDITOR=vi tools/issue.sh open --editor describe_problem

The `-e` option is equivalent to `--editor`.  Set `EDITOR` to one
executable, not a command with arguments.  You may edit the template's
ID and short subject; both must remain non-empty and valid.
See the [tool instructions](tools/README.md) for validation rules and
exit statuses.

The tool generates a 14-digit UTC timestamp ID, incrementing it
numerically if an open or closed ticket already uses it.  It writes
`issues/open/ID_SHORT_SUBJECT.md` and appends the ticket's link and full
title to `ISSUES.md`.  Opening requires Git and stages the new ticket
and updated list, including any existing worktree edits to the list.
Unrelated staged changes are preserved.  The tool does not commit or
push changes.  Run only one instance at a time.

Describe the problem or proposed improvement clearly.  For a bug,
include reproduction steps, expected and actual behaviour, and relevant
system or version information.  For a proposal, explain the intended
behaviour and any unresolved choices.

## Update a ticket and contribute changes

Edit the existing ticket to record clarifications, decisions, progress
and verification results.  Keep the ID and short subject in its metadata
consistent with its filename.  If its pathname or full title changes,
update the corresponding entry in `ISSUES.md` as well.

Include the ticket changes in your contribution alongside the relevant
code or documentation changes.  Use the local ticket ID or pathname in
review discussions so readers can find the record without a GitHub
issue number.

Follow the project's [document standards][document-standards] when
editing documentation.  Ticket descriptions and titles do not require
British spelling or two spaces between sentences; contributors may
choose their own spelling and sentence spacing.  This exception also
covers the short subject in the filename and the ticket's `subject`
metadata.  Other document standards and ticket format requirements,
including filename character restrictions, still apply.

AI agents may automatically apply British spelling and double spacing
when assisting with tickets, even if the contributor chose otherwise.
Have any AI agent read [AGENTS.md](AGENTS.md) before making changes.

## Close a resolved ticket

Closing a GitHub issue, merging a contribution, or using a closing
keyword does not update a repository ticket automatically.  Record the
resolution and verification results in the ticket, then run the tool
from the repository root with its full ID or pathname:

    tools/issue.sh close 20261114162351
    tools/issue.sh close issues/open/20261114162351_closing_ticket.md

The command sets `status: closed`, moves the file to `issues/closed/`
with the same filename, and removes its bullet from `ISSUES.md`.
It requires a Git-tracked ticket and uses `git mv` to stage the rename,
preserving the ticket's previously staged contents.  It also stages the
updated list, including any existing worktree edits to it.  The closed
metadata and other worktree-only ticket edits remain unstaged.
If updating or staging fails, the operation is rolled back and previous
staging is restored.  See the [tool instructions](tools/README.md) for
pathname rules and exit statuses.

Include the ticket move, resolution and index update in your
contribution.  Keep the closed file as the issue history.  The tool
does not commit or push these changes.  Stage the remaining edits after
reviewing them.

Before submitting, review both the ticket and index changes, including
new files and moves.  Make sure every open-list link points to the
matching open ticket and that closed tickets no longer appear there.

[document-standards]: .agents/skills/document-standards/SKILL.md
