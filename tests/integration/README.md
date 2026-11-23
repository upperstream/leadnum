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

Build the executable and run the licensing and help tests from the
repository root with `make test-integration` (or `make it`).  The
`make test` target currently runs the same suites; unit tests remain
planned.
Both suites run even if the first fails.  Either failure makes the
target return non-zero.

### Licensing tests

To test an executable directly:

    sh tests/integration/license.sh /absolute/path/to/leadnum

Omit the argument to use `leadnum` in the repository root.  Relative
executable paths are resolved from the invoking working directory.
The tests require only a POSIX shell and POSIX utilities.  Temporary
files are created under `TMPDIR`, or the invoking working directory
when it is unset, and removed on exit.

The 50 cases cover `-L`, `--license`, and `--licence`, including:

* Exact output compared byte for byte with `LICENSE.txt`, successful
  exit status, and empty standard error.
* Repeated aliases and short-option clusters, without duplicate output.
* Precedence over invalid options, missing option values, selection-mode
  conflicts, and missing filename lists.
* No renaming or changes to fixture contents.
* Option-prefix boundaries at `--` and the first positional filename.
* Informational-looking tokens consumed as list-file option values.
* Rejection of long-option abbreviations and unexpected values.

Each case uses a separate disposable directory.  Output comparisons
include trailing whitespace and the final newline.  Error and warning
expectations follow the
[diagnostic catalogue](../../docs/diagnostics.md).
The script reports each case and returns non-zero if any case fails.

Build the current partial executable with `make build`.  Only recognised
help or licensing requests produce output.  Other invocations do
nothing and return status `0`, so full-contract filename warnings and
invalid-option diagnostics are expected to fail until implemented.
No replacement command-line implementation is supplied by these tests.

Run the current licensing-selection checks separately:

    sh tests/integration/license.sh ./leadnum --licensing-only

This selection checks exact licensing output, silent fallback when no
informational request is selected, parsing boundaries, consumed values,
and unchanged help behaviour.  It omits the default suite's filename
warnings and invalid-option diagnostics without changing their
full-contract expectations.

### Help tests

Run the complete help suite against the built executable:

    sh tests/integration/help.sh ./leadnum

The same optional executable-path rules and temporary-file requirements
apply as for the licensing suite.  These tests check exact usage output
with its `Usage:` header, all three aliases, repetition, short-option
clusters, precedence, and unchanged disposable fixtures.  Boundary
checks use licensing as a lower-priority informational request to
distinguish help from positional filenames and consumed option values.

For the currently implemented help-selection slice alone, run:

    sh tests/integration/help.sh ./leadnum --help-only

This selection omits three full-contract cases: two invalid-value
diagnostics and a normal filename warning.  The default suite retains
those cases and reports their failures until those features exist.
