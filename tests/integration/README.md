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

## Licensing tests

Build the executable and run the licensing tests from the repository
root with `make test-integration` (or `make it`).  The `make test`
target currently runs the same suite; unit tests remain planned.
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

Build the current licensing-only executable with `make build`.
It prints the licence regardless of its arguments, so the cases for
option-prefix boundaries, consumed option values, and invalid options
are expected to fail until the full CLI is implemented.  The make
targets propagate this failure rather than ignoring it.  No replacement
command-line implementation is supplied by these tests.
