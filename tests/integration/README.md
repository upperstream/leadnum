# Integration tests

## Issue ticket tests

Run the ticket tool tests from the repository root:

    sh tests/integration/issue.sh

An optional argument selects another copy of `tools/issue.sh`.
Set `ISSUE_SHELL` to select the shell used to run the tool, for example:

    ISSUE_SHELL=dash sh tests/integration/issue.sh
    ISSUE_SHELL=bash sh tests/integration/issue.sh

The tests use disposable ticket roots under `TMPDIR`, which must name
an existing writable directory.  They do not modify repository tickets.
The ticket tests require Git and initialise disposable repositories
to check staging, file contents and rollback.  One fixture creates a
baseline commit to verify a staged rename against existing history.
See the [tool instructions](../../tools/README.md) for its interface.

## Executable tests

Build the executable and run the licensing, help, version, and rename
tests from the repository root with `make test-integration` (or
`make it`).  The `make test` target currently runs the same suites;
unit tests remain planned.
Each suite runs even if an earlier one fails.  Any failure makes the
target return non-zero.

### Licensing tests

To test an executable directly:

    sh tests/integration/license.sh /absolute/path/to/leadnum

Omit the argument to use `leadnum` in the repository root.  Relative
executable paths are resolved from the invoking working directory.
The tests require only a POSIX shell and POSIX utilities.  Temporary
files are created under `TMPDIR`, or the invoking working directory
when it is unset, and removed on exit.

The 92 cases cover `-L`, `--license`, and `--licence`, including:

* Exact output compared byte for byte with `LICENSE.txt`, successful
  exit status, and empty standard error.
* Repeated aliases and short-option clusters, without duplicate output.
* Precedence over invalid options, missing option values, selection-mode
  conflicts, and missing filename lists.
* No renaming or changes to fixture contents.
* Option-prefix boundaries at `--` and the first positional filename.
* Informational-looking tokens consumed as list-file option values.
* Rejection of inexact long-option names and unexpected values.

Each case uses a separate disposable directory.  Output comparisons
include trailing whitespace and the final newline.  Error and warning
expectations follow the
[diagnostic catalogue](../../docs/diagnostics.md).
The script reports each case and returns non-zero if any case fails.

Build the executable with `make build`.  No replacement command-line
implementation is supplied by these tests.

Run the focused licensing acceptance checks with:

    sh tests/integration/license.sh ./leadnum --licensing-only

This selection runs the default cases and adds further checks of
precedence over help, short-option clusters, parsing boundaries, and
consumed option values, for 184 cases in total.  Because list
processing is not yet implemented, `-f` list cases expect no output
and status `0`.

### Help tests

Run the complete help suite against the built executable:

    sh tests/integration/help.sh ./leadnum

The same optional executable-path rules and temporary-file requirements
apply as for the licensing suite.  These tests check exact usage output
with its `Usage:` header, all three aliases, repetition, short-option
clusters, precedence, and unchanged disposable fixtures.  Boundary
checks use licensing as a lower-priority informational request to
distinguish help from positional filenames and consumed option values.

For the focused help acceptance checks alone, run:

    sh tests/integration/help.sh ./leadnum --help-only

This selection omits three full-contract cases from the default suite:
two invalid-value diagnostics and a normal filename warning.

### Rename tests

Run the positional rename suite against the built executable:

    sh tests/integration/rename.sh ./leadnum

The same optional executable-path rules and temporary-file requirements
apply as for the licensing suite.  The script must run under `dash` and
other POSIX shells.  Non-ASCII and invalid filenames are created with
octal escapes, so the script itself is plain ASCII.

The 309 cases cover `leadnum [-v] [--] file ...`, including:

* Renames for each accepted number form in the
  [syntax rules](../../docs/syntax.md): ASCII and fullwidth digits,
  leading zeroes, decimal and range numbers, every wrapper, closing
  parentheses, single-character forms at their range boundaries, and
  each separator class.
* Skip warnings for names without a matching leading number and for
  names already in canonical form.
* Relative, absolute, `./`, and `dir/../dir` spellings, with messages
  keeping the supplied directory spelling.
* Deduplication by absolute pathname, including through a directory
  symbolic link, and processing in C byte order.
* Symbolic-link sources and destinations, existing destinations,
  directories, FIFOs, missing files, and parent-resolution failures.
* Stopping at the first error without rolling back earlier renames.
* Invalid UTF-8 pathnames, escaping in diagnostics, and the
  1024-entry limit.
* Option-prefix boundaries and every command-line syntax and
  selection diagnostic.
* Exact `-v` and `--verbose` output, repeated and clustered flags,
  supplied path spellings, deduplication, ordering, and escaping.
* Fatal verbose output failures, including broken pipes, with no
  rollback of the completed rename or processing of later entries.

Each case checks the exit status, exact standard output and standard
error, the resulting directory listing, file contents, and link
targets as applicable.  Output-failure cases check the status,
diagnostics, and filesystem rather than comparing failed output.
The suite does not test entry-error continuation with `-k` or
processing of `-f` lists.

Cases that need a non-root user or `/dev/full` are reported as skipped
when that requirement is not met.  The case-sensitivity check is
skipped on a case-insensitive filesystem.
