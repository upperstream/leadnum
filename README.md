# leadnum

The planned `leadnum` command-line tool renames files by normalising the
leading numeric part of each filename.  It converts accepted number
forms to unpadded ASCII digits, retaining decimal full stops and range
hyphens, then one space, leaving the remainder of the filename
unchanged.  It does not edit file contents.

For example:

    Before: ③．third_section.txt
    After:  3 third_section.txt

See [number syntax](docs/syntax.md) for accepted input forms and
canonical output rules.

## Availability

A licensing-only executable is available.  Every invocation prints
the complete licence to standard output, ignores all arguments, and
returns status `0`.  It does not rename files.  The intended usage
below is not implemented yet, and no installation procedure is
available.

Build and run this initial executable:

    make build
    ./leadnum

The build requires a C17 compiler, make, and a POSIX shell and
utilities.  On Linux, the default compiler is `musl-gcc`; elsewhere,
it is `cc`.
Override it with a make command-line assignment such as
`make build CC=musl-gcc`.  Use `make clean` to remove the executable.
Invocation of `make` without a target prints the available targets.

## Intended usage

Rename specified files:

    leadnum '③．third_section.txt' '03 notes.txt'

Select files from a file containing a filename list:

    leadnum --file=filenames.txt

Choose exactly one of two ways to select files: positional filenames or
a single `-f` (`--file`) option.  They are mutually exclusive: they may
not be combined, and `-f` may be given at most once.

Put all options before positional filenames.  Option parsing stops at
the first positional filename or at `--`; it does not resume later.
Long and short options obey the same stopping rules.
Help, version, and licensing options have no exception to these rules.
Long options taking a value require `=`: use `--file=filenames.txt`,
not `--file filenames.txt`.  Short options may take an attached or
separate value: `-ffilenames.txt` and `-f filenames.txt` are equivalent.
Long-option names must be exact, without abbreviations.  An empty
`--file=` value is invalid.  Options taking no value reject an `=`
suffix: `--help=yes` and `--help=` are errors, not help requests.
Use `--` to pass a filename beginning with a hyphen:

    leadnum -- '-3 notes.txt'

This treats `-3 notes.txt` as a filename, not an option; it does not
match the leading-number syntax and remains unchanged.

Supplied pathnames on POSIX platforms, including Cygwin, must be valid
UTF-8.  This includes positional filenames and the list-file pathname.
Native Windows filename arguments must be valid UTF-16, without
unpaired surrogates.  Malformed sequences are rejected, not replaced.
Non-UTF-8 POSIX filenames are not supported.

Invalid pathname encoding gives status `42`, checked before filesystem
access but after selecting any informational output.  With `-k` or
`--keep-going`, an invalid positional entry is skipped; without either
option, it stops the invocation.  An invalid list-file pathname is
fatal even with these options.

Filename lists are encoded in UTF-8.  A UTF-8 byte order mark (BOM) at
the start of a list is ignored.  Each non-comment line names one file.
Lines whose first character is `#`, empty lines, and whitespace-only
lines are ignored.  For that purpose, whitespace is only ASCII space
(U+0020) and horizontal tab (U+0009).  NO-BREAK SPACE and
ideographic space are filename content.  If `-f` is given and
the list has no usable entries after those ignores and no error has
occurred, the program exits with status `0`.
Nothing is renamed and no warning is printed.  This is not the same
as invoking `leadnum` with no arguments, which prints help.
LF (`\n`), CR (`\r`), and CRLF (`\r\n`) line
endings are accepted on every platform, both list files and standard
input.  CRLF counts as one line ending.  Line endings are not part of
filenames.  A final unterminated line is handled normally.

Each list line is checked before it is classified.  The line
without its terminator must be valid UTF-8, must not contain a
NUL byte, and must not be longer than 4096 bytes.  A line that
fails any of these checks is an error, not a filename.  Without
`-k` or `--keep-going`, the first such line stops the program and
no files are renamed.  With either option, that line is skipped
and reading continues.  Invalid UTF-8 gives status `42`, an embedded
NUL byte gives `22`, and a line exceeding 4096 bytes excluding its
terminator gives `38`.  The first error still determines the final
status if every line is discarded and no entries remain to rename.

If a record violates multiple checks, excessive length takes
precedence, then an embedded NUL byte, then invalid UTF-8.  Only one
diagnostic is printed for that record.  With `-k` or `--keep-going`,
the rest of an overlong record is consumed before reading the next.

A list-file open or read failure stops the invocation even with `-k`
or `--keep-going`.  This includes standard input selected with `-f -`.
No files are renamed from a partially read list.

Use `-f -` (or `--file=-`) to read a list from standard input:

    leadnum -f -

To process regular files below a directory, use `find(1)` to make a
filename list:

    find directory -type f -print | leadnum -f -

This pipeline uses newline-terminated names, so pathnames that
contain CR, LF, or NUL cannot be represented.  Empty lines,
whitespace-only lines, and lines whose first character is `#` are
ignored.  The 4096-byte line limit and 1024-entry limit still
apply.

A symbolic link used as the list-file argument to `-f` is followed to
open the list.  Symbolic links named inside the list are renamed as
links, with their targets left unchanged.

Duplicates are silently removed so each file is processed at most
once.  When two paths resolve to the same absolute pathname, the
first spelling in input order is kept for messages and for the
destination directory spelling.

Positional filenames and filename-list entries are limited to 1024
entries before deduplication.  Exceeding that limit gives status `7`;
memory allocation failure for the entry list gives status `12`.
Both stop the program before any rename is attempted.

Entries are processed in C locale byte order, independent of the
locale.  Files from the same directory are grouped together.

Paths may be absolute or relative.  Relative paths are based on the
working directory from which you invoke `leadnum`, not the directory
containing the executable.  This also applies to paths inside filename
lists; they are not relative to the list file's location.

Duplicates are identified by absolute pathname, after converting
relative paths to absolute form.  Comparison is always case-sensitive,
even on a case-insensitive filesystem.  Different absolute pathnames,
including hard links to the same file, are treated as distinct inputs.

Paths through directory symbolic links are resolved to identify
duplicates, but a final symbolic link remains the rename target.
Native Windows uses Windows pathname rules.  Alternate paths that
resolve to the same absolute pathname are deduplicated.

Resolution happens in input order, before sorting.  A failure uses
the cause-based statuses described below, not a single resolution-error
status.  Without `-k` or `--keep-going`, the first such failure stops
the program before any files are renamed.  With either option,
remaining paths are still resolved, then only the successful ones are
deduplicated and processed.
Paths that failed to resolve are not treated as duplicates of
each other.

Symbolic links may be renamed just like regular files.  Their final
link component is not dereferenced or followed; the link itself is
renamed, and its target is retained unchanged.  For example, a link
named `3. link.txt` pointing to
`../5. realfile.txt` is renamed to
`3 link.txt`, while it continues to point to `../5. realfile.txt`.
A broken symbolic link is still renamed as a link.

If the metadata of a supplied directory entry cannot be read, that
is an error.  Without `-k` or `--keep-going`, the first such
failure stops the program.  A missing file is status `2`.
Permission denied is status `13`; an actual I/O failure is status `5`.
If destination inspection fails, it is not overwritten and the
failure uses its cause-based status.

Regular files and symbolic links are eligible for renaming.  Irrelevant
files, including special files such as device files and files marked
hidden by filesystem attributes or flags, are successfully skipped with
a warning for each file.  A leading `.` does not make a file hidden.
Hiddenness is read from the supplied directory entry, not from a
symbolic-link target.  Hidden attributes are recognised on native
Windows, Cygwin, macOS, and FreeBSD.  Files on NetBSD, OpenBSD, and
Linux are not skipped as hidden.

An otherwise eligible, non-hidden name beginning with `.` has no
matching number prefix, because the dot precedes any numeric part, so
it is skipped with a warning as unmatched.

Files already in canonical form are successfully skipped with a warning.

After inspection, directories are rejected before any skip warning.
Unsupported file types take precedence over hiddenness; hiddenness
takes precedence over number matching.  Each skipped entry produces
one warning.  See the [diagnostic catalogue](docs/diagnostics.md) for
the exact messages.

Successful renames print nothing by default.  With `-v` or `--verbose`,
each completed rename is printed to standard output:

    renamed: "old" -> "new"

The old pathname is printed as supplied.  The new pathname keeps the
supplied directory spelling and changes only the final filename.  Files
that are skipped do not produce this verbose line.

Error and warning diagnostics use these general formats:

    leadnum: ERROR: message
    leadnum: WARN: message

Both error and warning diagnostics are sent to standard error.

The message explains what happened and what action, if any, you should
take next.  It identifies the affected pathname or option when needed.
Every pathname in error, warning, and successful-operation output uses
the spelling supplied by the user, not an internally resolved absolute
pathname.

Diagnostics use fixed English wording rather than locale-dependent
operating-system messages.  Malformed filename-list records identify
the list source and a one-based line number; standard input is named
explicitly.  For an unmapped native failure, the diagnostic includes
the original numeric error code and its symbolic name when available.
Native diagnostic codes may vary between platforms, unlike leadnum's
fixed exit statuses.

Output-write and output-flush failures stop the invocation even with
`-k` or `--keep-going`.  Help, version, and licensing output must also
be delivered successfully before the program returns success.
Completed renames are not rolled back; the first recorded error still
determines the final exit status.

If standard output fails, one diagnostic is attempted on standard
error.  If standard error fails, processing stops without further
diagnostics or redirecting errors to standard output.  Broken pipes
are handled as output errors.

Pathnames and other quoted user input appear in double quotes.
Ordinary Unicode text remains readable as UTF-8.  Double quotes and
backslashes are escaped as `\"` and `\\`; tab, carriage return, and
newline appear as `\t`, `\r`, and `\n`.  Other ASCII controls, DEL,
and invalid UTF-8 bytes appear as `\xHH`.  Unicode control and format
characters, and line and paragraph separators, appear as `\u{HEX}`.
Unpaired UTF-16 surrogates appear as `\uHHHH`.  Hexadecimal digits
are uppercase, with two digits for byte escapes and four for
surrogate escapes.

Each diagnostic and verbose rename occupies one physical line.
For example, `"notes\nnext.txt"` represents a pathname containing
a newline; `"notes\\nnext.txt"` contains a literal backslash and `n`.
These representations are not shell quoting.  Escaping does not
change filenames or permit otherwise invalid input encodings.

Program messages are in English regardless of your locale or the system
locale.  Pathnames and other quoted user input retain their supplied
spelling, subject to the output escaping described above.

An ASCII digit run followed immediately by `st`, `nd`, `rd`, or `th`
is prose, not a rename target.  Matching ignores case and does not
require linguistic pairing.  For example, `3rd file.txt` and
`3rdfile.txt` are treated as prose.  An
integral number, an ASCII full stop, and a fractional number form one
valid number, so `3.5 report.txt` is recognised as a numeric prefix.
It is already canonical and is not renamed.  A trailing closing
parenthesis is removed from a numeric form, so `3.5) report.txt` is
renamed to `3.5 report.txt`.  Ranges follow the same rule:
`3-5 sections.txt` remains unchanged, while `(3-5) articles.txt` is
renamed to `3-5 articles.txt`.

Continue processing after an error:

    leadnum --keep-going '③．third_section.txt' '03 notes.txt'

A name that refers to a directory rather than a regular file fails
with status `21`: a positional argument, an entry in a filename
list, or the list file itself.  Invalid supplied pathname encoding,
or an encoding failure during conversion for the platform, gives
status `42`.

Failures use the same cause-based statuses for list-file access,
path resolution, metadata inspection, rename operations, and output:

* `1`: operation not permitted, or a cause without an explicit mapping.
* `2`: a required file or directory does not exist.
* `5`: an actual I/O failure.
* `13`: permission denied.
* `20`: a directory component is not a directory.
* `28`: no space left on device.
* `30`: an operation requires writing to a read-only filesystem.
* `32`: a broken pipe.
* `38`: a pathname or component exceeds a platform limit.

Diagnostics identify the actual cause, including when status `1` is
used as a fallback.  A missing final destination is not an error.

Without `-k` or `--keep-going`, the program terminates at the first
error.  With either option, entry-specific, non-fatal errors do not
prevent the remaining files from being handled.  The entry-list
limit, invalid list-file pathname encoding, list-file open or read
failure, output-write or output-flush failure, and any allocation
failure stop the invocation even with these options.  Allocation
failure gives status `12` when no earlier error was recorded.  If
different errors occur, the final exit status is the code of the first
error, even when a later error is fatal.  Earlier successful renames are
not rolled back.  Warnings for successfully skipped irrelevant files
do not affect the exit status.

The documented exit-status numbers are the same on every supported
platform; they are not native operating-system error numbers.

If the canonical destination is a symbolic link, it is replaced with
the renamed source.  Its target is not renamed or modified.  If the
destination is a regular file, it is not overwritten and the operation
fails with status `17`.
Other existing destination types are not overwritten and fail with
status `1`.  Rename errors use the cause-based assignments
above, with `1` for an unmapped cause.
If the operating system or filesystem rejects symbolic-link
replacement, including on Windows, the operation fails using those
same cause-based statuses.  The destination link is not deleted first.
A missing destination does not itself cause an error.
There is no extra lock or retry if another process changes a source
or destination between inspection and rename.  Earlier successful
renames are kept after any later failure; no rollback is performed.

Display help, version information, or licensing text:

    leadnum --help
    leadnum --version
    leadnum --licence

Help takes precedence over version information, which takes precedence
over licensing text.  These options display information without
renaming files.  When invoked without arguments, `leadnum` prints the
help message and exits successfully, as if `-h` had been given.

Informational options are recognised only before the first filename
or the end-of-options marker.  Both `leadnum --help file.txt` and
`leadnum -vh file.txt` print help.  In contrast,
`leadnum file.txt --help` and `leadnum file.txt -vh` each select two
filenames without requesting help.  An argument consumed as an
option value is not an informational request: `leadnum -f --help`
selects a list file named `--help`, and `leadnum -fh` selects one
named `h`.

Invalid options and invalid parameters for valid options print an error
message to standard error and exit with status `255`.  Informational
options take precedence over those errors, so no error is reported and
the program exits successfully when an informational option is given.

Combining positional arguments with `-f` prints an error message to
standard error and exits with status `22`.  Giving `-f` more than once
has the same result.

Without informational output, only the first command-line syntax error
is reported, before any selection-mode conflict.  With valid syntax,
a repeated list-file option is rejected before mixed selection modes
or a missing input selection.  Invocations such as `leadnum -v` or
`leadnum --` without any input selection give status `22`.  Invocation
without arguments still prints help and exits successfully.

## Intended platforms

The following systems define the intended initial platform coverage;
compatibility has not yet been verified:

* FreeBSD 14.4 or later.
* NetBSD 10.0 or later.
* OpenBSD 6.4 or later.
* Popular Linux distributions with kernel 4.18 or later.
* macOS Sonoma or later.
* Windows 10 version 1809 or later.

Intended Linux platforms include RHEL 8 or later, Debian 11 or later,
Ubuntu 22.04 or later, Arch Linux, and their descendants.  Debian and
Arch Linux families are planned to work with or without systemd.  These
targets do not limit compatibility with other distributions or
platforms.  Official Arch Linux coverage is x86_64; aarch64 derivatives
remain additional compatibility targets.  Alternate-init Arch-family
coverage refers to derivatives, not official Arch Linux.

The planned processor architectures are x86_64 and aarch64.  Other
suitable platforms may also work.
Native Windows builds are planned for x86_64 and aarch64, without a
Cygwin or MSYS2 runtime requirement.  Cygwin builds are planned for
x86_64 only and may require `cygwin1.dll` in addition to Windows
system DLLs.  Release-specific installation requirements are not yet
available.

## Distribution

Releases will be provided primarily as source tarballs containing the
program source and documentation files.  Prebuilt distribution packages
for every suggested platform are out of scope.  Prebuilt binaries are
currently suggested for FreeBSD, NetBSD, OpenBSD, Linux using musl, and
macOS, on both x86_64 and aarch64.  Each prebuilt binary release will be
accompanied by documentation files.

Only verified binary variants will be published; unavailable variants
will be identified explicitly.  Planned binary archives will include
the executable, documentation, and a build report.  Source and binary
archives will be accompanied by a `SHA256SUMS` file.  No released
artifacts or verified binary variants are available yet.

## Further help

Relative documentation links in this file refer to the source tree.
Planned installations will include a formatted `leadnum.1.txt` beside
this README, as well as the manual page described below.

See [number syntax](docs/syntax.md) for the filename formats that the
program is intended to recognise.

A [draft section 1 manual page](man/man1/leadnum.1) is available as mdoc
source.  Once installed, it will be available with `man 1 leadnum` or
`man leadnum`.

## Planned make targets

The `help`, `build`, `clean`, `test-integration` (`it`), and `test`
targets are available.  The current `build` target builds the
licensing-only executable without unit tests.  There is no unit-test
suite yet, so `test` currently runs only the integration tests.
Unit-test gating and the remaining targets describe the planned
interface, not verified build or installation procedures:

* `make help`: print the available targets.  This is the default target.
* `make build`: build the executable.  Running unit tests first remains
  planned.
* `make clean`: remove the executable and intermediate build files.
* `make install`: install the artifacts built by `make build` in the
  predefined installation location.  It does not build or test the
  program, and fails if the executable is missing or out of date.
* `make test-unit` (or `make ut`): run the unit tests.
* `make test-integration` (or `make it`): build the executable and run
  the integration tests.
* `make test`: run all available tests.  Running both the unit and
  integration tests remains planned until the unit-test suite exists.
* `make man`: regenerate the formatted plain-text manual using mandoc.
* `make dist`: create the source-distribution tarball.

The current integration suite checks the intended full CLI and fails
for option parsing not yet implemented by the licensing-only program.
Both test targets return a non-zero status when the suite fails.

See the [build specification](docs/SPEC.md#build-command-contract) for
the development requirements and build policies.

## Contributing with AI Agents

This applies to any work an agent does in this repo -- code,
documentation, and project scaffolding/maintenance.

Have your agent read [AGENTS.md](./AGENTS.md) first; project-specific
skills live in [`.agents/skills/`](./.agents/skills/).

## Licence

The project uses the 2-Clause BSD license.
See [LICENSE.txt](LICENSE.txt) for the full licensing text.

Copyright (c) 2026 Upperstream.

[commits]: .agents/skills/vcs-commit-message-standards/SKILL.md
[attribution]: .agents/skills/vcs-commit-message-attribution/SKILL.md
