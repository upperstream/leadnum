# leadnum

The `leadnum` command-line tool renames files by normalising the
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

A partial executable is available.  The `-h`, `-H`, and `--help`
options print usage to standard output and exit with status `0` when
the output succeeds.  Invocation without arguments prints the same
usage.  Help follows the option-prefix and precedence rules below.
The `-V` and `--version` options print `leadnum 0.0.1` and exit with
status `0` when the output succeeds, unless help takes precedence.
The `-L`, `--license`, and `--licence` options print the complete
licence unless help or version output takes precedence.

Positional filenames (`leadnum [--] file ...`) are renamed as
described below on POSIX systems, and invalid options and selection
conflicts are reported.  Use `-v` or `--verbose` before the filenames
to print each completed rename.  Use `-n` or `--dry-run` before the
filenames to preview renames without performing them.  The `-k` option is accepted but does
not yet change processing.  Filename lists selected with `-f` are not
yet read: such an invocation prints nothing and returns status `0`.
Native Windows support and installation are not yet available.  The
usage forms describe the intended full CLI.

Build and run this executable:

    make build
    ./leadnum --help

The build requires a C17 compiler, make, and a POSIX shell and
utilities.  On Linux, the default compiler is `musl-gcc`; elsewhere,
it is `cc`.
Override it with a make command-line assignment such as
`make build CC=musl-gcc`.  Use `make clean` to remove the executable.
Invocation of `make` without a target prints the available targets.
Install a built executable with `make install`.  It does not depend
on `build` or `test`; if the executable is missing or out of date,
it fails and tells the user to run `make build` first.  Use
`PREFIX`, `BINDIR`, `DATADIR`, `MANDIR`, and `DOCDIR` on the make
command line to choose destinations; by default the executable goes
to `/usr/local/bin`, the manual to `/usr/local/share/man/man1`,
and documentation to `/usr/local/share/doc/leadnum`.

A continuous integration workflow automatically builds and tests the
executable on push events, running on Ubuntu and macOS runners.

## Intended usage

### Selecting files

Rename specified positional files:

    leadnum '③．third_section.txt' '03 notes.txt'

Or select files from a list file:

    leadnum --file=filenames.txt

Positional arguments and the single `-f` (`--file`) option are mutually
exclusive and may not be combined.  Giving `-f` more than once is an
error.  Use `-f -` (or `--file=-`) to read the list from standard input:

    find directory -type f -print | leadnum -f -

A filename list is encoded in UTF-8.  An initial UTF-8 byte order mark
(BOM) is ignored.  Empty lines, whitespace-only lines (ASCII space and
tab), and lines whose first character is `#` are ignored.  LF, CR, and
CRLF line endings are accepted across all platforms.  Each record is
limited to 4096 bytes excluding its terminator and must not contain
embedded NUL bytes or invalid UTF-8.  If a list yields no usable
entries after ignores and errors, `leadnum` exits with status `0`.

Positional filenames and list entries are limited to 1024 entries before
deduplication.

### Command-line options

* `-f`, `--file=FILE`: read filenames from `FILE` (or `-` for stdin).
* `-n`, `--dry-run`: preview renames without performing them.
* `-k`, `--keep-going`: continue processing after non-fatal entry
  errors.
* `-v`, `--verbose`: print each completed rename to standard output.
* `-h`, `-H`, `--help`: print help text and exit with status `0`.
* `-V`, `--version`: print version information and exit with status `0`.
* `-L`, `--licence`, `--license`: print licensing text and exit with
  status `0`.

Help takes precedence over version information, which takes precedence
over licensing text.  These informational options display information
without renaming files.  Invocation without arguments prints help and
exits with status `0`.

Option parsing stops at the first positional filename or at `--`; it
does not resume later.  Long and short options follow the same stopping
boundaries.  Long options taking a value require `=`: `--file=names.txt`
is valid; `--file names.txt` is an error.  Short options accept attached
or separate values: `-fnames.txt` and `-f names.txt`.  Long option names
must be exact; abbreviations are rejected.  Options taking no value
reject an `=` suffix.  Use `--` to pass a filename starting with a
hyphen:

    leadnum -- '-3 notes.txt'

### Processing rules

Pathnames must be valid UTF-8 on POSIX systems (including Cygwin) and
valid UTF-16 on native Windows.  Non-UTF-8 POSIX pathnames and unpaired
UTF-16 surrogates are rejected.

Paths may be absolute or relative to the current working directory at
invocation.  Entries are resolved to absolute pathnames and sorted in C
locale byte order.  Duplicates are identified by case-sensitive absolute
pathname comparison and silently removed, keeping the first supplied
spelling for output messages and destination directory paths.

Symbolic links are eligible for renaming.  The link itself is renamed,
retaining its link target unchanged; broken links remain eligible.  A
symbolic link passed as the list-file argument to `-f` is followed to
read the list.

Regular files and symbolic links are eligible for renaming.  Irrelevant
files (special files, device files, and files marked hidden by
filesystem attributes) are skipped with a warning.  A leading `.` does
not mark a file hidden.  Directories are rejected with an error.  Files
already in canonical form, and names without a matching number prefix,
are skipped with a warning.

If the canonical destination exists as a symbolic link, it is replaced
in a single rename operation without deleting it first.  If it exists as
a regular file, it is not overwritten and fails with status `17`.  Other
existing destination types fail with status `1`.

With `-v` or `--verbose`, each completed rename prints one line to
standard output:

    renamed: "old" -> "new"

With `-n` or `--dry-run`, each proposed rename prints one line to
standard output in the same form, replacing `renamed` with `rename`:

    rename: "old" -> "new"

No file is renamed, created, overwritten or deleted in dry-run mode.
Skipped files do not produce this line.

### Diagnostics and exit statuses

Error and warning messages are sent to standard error:

    leadnum: ERROR: message
    leadnum: WARN: message

Messages are in fixed English using British spelling.  Pathnames and
quoted user input appear in double quotes with C-style escaping for
quotes, backslashes, ASCII control characters, and invalid byte
sequences.  Every diagnostic and verbose rename occupies one line.

Without `-k` or `--keep-going`, the program stops at the first error.
With either option, entry-specific non-fatal errors are skipped, and
processing continues for the remaining entries.  The entry-list
limit, invalid list-file encoding, list open/read failures, allocation
failures, and output write/flush failures are fatal even with `-k`.
The final exit status is always the code of the first error encountered,
even if later errors occur or a fatal error ends the run.  Successful
renames are not rolled back on subsequent failures.

Exit statuses use fixed numbers across all platforms:

* `0`: success (or empty list after ignores).
* `1`: operation not permitted (`EPERM`), an unmapped failure cause, or
  an unsupported existing destination type.
* `2`: a required file or directory does not exist (`ENOENT`).
* `5`: an I/O failure (`EIO`).
* `7`: the entry list exceeds 1024 entries (`E2BIG`).
* `12`: memory allocation failure (`ENOMEM`).
* `13`: permission denied (`EACCES`).
* `17`: canonical destination already exists as a regular file
  (`EEXIST`).
* `20`: a directory component is not a directory (`ENOTDIR`).
* `21`: a specified name refers to a directory rather than a file.
* `22`: selection-mode conflict, repeated `-f`, missing input selection,
  or an embedded NUL byte in a list line (`EINVAL`).
* `28`: no space left on device (`ENOSPC`).
* `30`: write required on a read-only filesystem (`EROFS`).
* `32`: a broken pipe (`EPIPE`).
* `38`: pathname exceeds limit, or list line exceeds 4096 bytes
  (`ENAMETOOLONG`).
* `42`: invalid pathname encoding or conversion failure (`EILSEQ`).
* `255`: invalid option or invalid option parameter.

See the [diagnostic catalogue](docs/diagnostics.md) for exact messages
and selection rules.

## Intended platforms

The following systems define the intended initial platform coverage;
compatibility has not yet been verified:

* FreeBSD 14.4 or later.
* NetBSD 10.0 or later.
* OpenBSD 6.4 or later.
* Popular Linux distributions with kernel 4.18 or later.
* macOS Sonoma or later.
* Windows 10 version 1809 or later.

Intended Linux distributions include RHEL 8, Debian 11, Ubuntu 22.04,
Arch Linux, and their descendants, with or without systemd.  Planned
processor architectures are x86_64 and aarch64.  Native Windows builds
target x86_64 and aarch64 without MSYS2/Cygwin runtime dependencies.
Cygwin builds target x86_64 and may depend on `cygwin1.dll`.

## Distribution

Releases will be provided primarily as source tarballs containing
program source and documentation.  Prebuilt binary archives are
suggested for FreeBSD, NetBSD, OpenBSD, Linux using musl, and macOS on
x86_64 and aarch64.  Archives will include the executable,
documentation, a build report, and a `SHA256SUMS` file.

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
targets are available.  The current `build` target builds the partial
executable without unit tests.  There is no unit-test suite yet, so
`test` currently runs only the integration tests.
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

The integration suites check the intended CLI behaviour implemented so
far.  Both test targets return a non-zero status when any suite fails.

See the [build specification](SPEC.md#build-command-contract) for
the development requirements and build policies.

## Contributing

Read [CONTRIBUTING.md](CONTRIBUTING.md) for the repository-local issue
workflow, including ticket creation, updates and closure.

### Contributing with AI Agents

This applies to any work an agent does in this repo -- code,
documentation, and project scaffolding/maintenance.

Have your agent read [AGENTS.md](./AGENTS.md) first; project-specific
skills live in [`.agents/skills/`](./.agents/skills/).

## Licence

The project uses the 2-Clause BSD license.
See [LICENSE.txt](LICENSE.txt) for the full licensing text.

Copyright (c) 2026 Upperstream.
