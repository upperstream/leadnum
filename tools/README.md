# Repository tools

## Issue tickets

Run the ticket tool from the directory containing `ISSUES.md` and the
`issues` directory.  It requires a POSIX shell and standard utilities.
It creates these paths if they are absent; it does not run Git commands.

Create an open ticket by supplying a short subject for the filename:

    tools/issue.sh add ticket_handling_tool

Enter the full issue title at the first prompt, then enter its details.
End the details with EOF (Ctrl-d on Unix-like terminals).  EOF at the
title prompt or Ctrl-c cancels creation with status `1`.

To write the ticket in an editor instead:

    EDITOR=vi tools/issue.sh add --editor ticket_handling_tool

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
appended to `ISSUES.md`.  Existing entries are left unchanged.  This
tool does not close or move existing tickets.  Run one instance at a
time; concurrent changes to the ticket root are not coordinated.

Print short help with any of these commands:

    tools/issue.sh help
    tools/issue.sh -h
    tools/issue.sh -H
    tools/issue.sh --help

Global help flags precede the verb.  Successful operations return `0`;
invalid command lines return `2`; cancellation and operational failures
return `1`.
