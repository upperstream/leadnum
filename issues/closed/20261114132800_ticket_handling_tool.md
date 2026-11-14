---
id: 20261114132800
subject: ticket_handling_tool
status: closed
---

# Create a tool to handle issue tickets

Create a shell script tools/issue.sh to handle issue tickets, which is
invoked:

    issue.sh add ticket_handling_tool

This tool creates a ticket file in ./issues/open directory with file
name led by the ticket id with separator `_`, followed by the given
short subject `ticket_handling_tools`.  Ticket id is a 14 column number
assigned by `TZ=UTC date +%Y%m%d%H%M%S` command, which is the short form
of ticket creation timestamp.  If this id conflicts existing id, it is
automatically incremented until it gets unique.  Upon creation, the root
issue list file is also updated.

Ticket files and the root issue list file are managed under version
control system such as Git.

## Command line syntax

The script `issue.sh` accepts a verb `add`, which instructs to create a
ticket:

    issue.sh add [-e|--editor] ticket_handling_tool

When `-e` or `--editor` is given this tool invokes a text editor
specified by `EDITOR` environment variable.  If this variable is
undefined or empty, or does not point to a valid program; the tool
prints an error message and immediately exits with status `2`.

Also `help` is allowed to print short usage help:

    issue.sh help

Global option flags `-h`, `-H`, and `--help` are also interpreted as if
`help` is given:

    issue.sh -h
    issue.sh -H
    issue.sh --help

"Global option flag" here means it must immediately follows `issue.sh`
and works across any verbs.

If the tool completes operation successfully, it exists with status `0`.

## Ticket creation

When the tool is invoked to create a ticket without `-e` or `--editor`
options, it asks the user the subject of the issue.  User input will be
assigned to the issue subject.  Typing Ctrl-c or Ctrl-d (Ctrl-z on
Windows) here can terminates the tool with status `1`

After that, the tool asks the user to input the issue detail.  User
input will be assigned to the issue detail.  User can input multiple
lines and typing Ctrl-d (Ctrl-z on Windows) tells the input completion.
If the user types Ctrl-c, the tool terminates the operation and exits
with status `1`.

When the tool is invoked with `-e` or `--editor` options, it creates a
temporary file with the ticket template, then opens the file with
specified editor.  After the user edit and saves the file, and closes
the editor; the tool moves the file to ./issues/open directory with the
proper file name.

Finally, the root issue list file is updated with the ticket entry.

## Ticket file format

Each ticket file has a preamble and body.

Preamble describes the ticket id, short subject, and ticket status:

    ---
    id: 202611141328
    subject: ticket_handling_tool
    status: open
    ---

Ticket body begins with a top-level header having the ticket subject and
abstract:

    # Create a tool to handle issue tickets
    
    A shell script what handles issue tickets, which is invoked:
    
        issue.sh add ticket_handling_tool
    
    This tool creates a ticket file in ./issues/open directory with file
    name led by the ticket id with separator `_`, followed by the given
    short subject `ticket_handling_tools`.  Ticket ID is assigned by
    `TZ=UTC date +%Y%m%d%H%S` command, which is the short form of ticket
    creation timestamp.  Upon creation, the root issue list file is also
    updated.

Details can follow with a second level header:

    ## Command line syntax
    
    The script `issue.sh` accepts a verb `add`, which instructs to create a
    ticket.  Also `help` is allowed to print short usage help.

## Root issue list file format

This file `./ISSUES.md` consists of a bullet item list of open ticket
files.  Each item has a link to the ticket file and its subject:

    # Open tickets
    
    * [202611141328](issues/open/202611141328_ticket_handling_tool.md) - Create a tool to handle issue tickets

Newer tickets are appended to the bottom.

## Ticket status

When a ticket is created, its status starts with `open`.  Although this
is out of scope of this ticket, the status will turn to `closed` when
this ticket gets solved.  Ticket file will be moved to ./issues/closed
directory, and the entry of this ticket in the root issue list file will
be deleted.
