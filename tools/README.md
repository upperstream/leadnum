# Repository tools

## Issue tickets

Run the ticket tool from the directory containing `ISSUES.md` and the
`issues` directory.  It requires a POSIX shell, standard utilities and
Git.  Ticket creation makes these paths if they are absent within a Git
worktree.  Closing additionally requires a ticket tracked in its index.

Create an open ticket by supplying a short subject for the filename:

    tools/issue.sh open ticket_handling_tool

Enter the full issue title at the first prompt, then enter its details.
End the details with EOF (Ctrl-d on Unix-like terminals).  EOF at the
title prompt or Ctrl-c cancels creation with status `1`.

To write the ticket in an editor instead:

    EDITOR=vi tools/issue.sh open --editor ticket_handling_tool

The `open` verb replaces `add`; the old verb is not supported.

The `-e` option is equivalent to `--editor`.  The `EDITOR` value must be
a single executable name or path, not a command with arguments.  Paths
containing spaces are supported.  An unset, empty or invalid value
fails with status `2` before ticket creation.

The editor opens a temporary Markdown template.  You may change its
`id` and `subject`; neither may be empty.  The ID must contain exactly
14 ASCII digits, and the short subject may contain only ASCII letters,
digits, underscores and hyphens.  The status must remain `open`, and
the body must start with a non-empty top-level title.  The final
filename and index entry use the edited ID and short subject.

New IDs use the UTC timestamp format `YYYYMMDDhhmmss`.  If an ID already
exists among open or closed ticket filenames, it is incremented
numerically until unique.  The ticket is saved as
`issues/open/ID_SHORT_SUBJECT.md`, and its link and full title are
appended to `ISSUES.md`.  Existing entries are left unchanged.  The new
ticket and updated list are staged, including any existing worktree
edits to the list.  Unrelated staged changes are preserved.

Close an open ticket by its full 14-digit ID or pathname:

    tools/issue.sh close 20261114162351
    tools/issue.sh close issues/open/20261114162351_closing_ticket.md

Pathnames may be absolute or relative to the current directory, but
must identify an open ticket in the current ticket root.  The command
sets its metadata to `status: closed`, moves it to `issues/closed/`
without changing its filename, and removes its bullet from `ISSUES.md`.
Other ticket contents and index entries are preserved.  An existing
destination is not overwritten.  If the issue list cannot be updated,
the command returns `1` and leaves the original ticket open.

Closing uses `git mv` through the script's `vcs_move` wrapper.
The rename and updated `ISSUES.md` are staged, including any existing
worktree edits to the list.  Previously staged ticket content follows
the ticket to its new path; closed metadata and other worktree-only
ticket edits remain unstaged.  Unrelated staged changes are preserved.

If updating or staging fails, either command rolls back its file changes
and restores the previous staging state.  Version-control operations
are isolated for future backend adaptation; configuration and other
backends are not currently supported.

Run one instance at a time; concurrent changes to the ticket root are
not coordinated.  Neither command commits or pushes changes.

Print short help with any of these commands:

    tools/issue.sh help
    tools/issue.sh -h
    tools/issue.sh -H
    tools/issue.sh --help

Global help flags precede the verb.  Successful operations return `0`;
invalid command lines and tickets not found in this project return `2`;
cancellation and operational failures return `1`.
