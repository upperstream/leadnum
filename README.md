# leadnum

The planned `leadnum` command-line tool renames files by normalising the
leading numeric part of each filename.  It converts accepted number
forms to ASCII digits followed by one space, leaving the remainder of
the filename unchanged.  It does not edit file contents.

For example:

    Before: ③．third_section.txt
    After:  3 third_section.txt

See [number syntax](docs/syntax.md) for accepted input forms and
canonical output rules.

## Availability

There is no working executable or installation procedure available
yet.  The examples below show planned usage and may change before
release.

## Intended usage

Rename specified files:

    leadnum '③．third_section.txt' '03 notes.txt'

Select files from a file containing a filename list:

    leadnum --file filenames.txt

Choose exactly one of two ways to select files: positional filenames or
a single `-f` (`--file`) option.  They are mutually exclusive: they may
not be combined, and `-f` may be given at most once.

Put options before positional filenames.  Option parsing stops at the
first positional filename or at `--`.  Use `--` to pass a filename
beginning with a hyphen:

    leadnum -- '-3 notes.txt'

This treats `-3 notes.txt` as a filename, not an option; it does not
match the leading-number syntax and remains unchanged.

Filename lists are encoded in UTF-8.  A UTF-8 byte order mark (BOM) at
the start of a list is ignored.  Each non-comment line names one file.
Lines whose first character is `#`, empty lines, and whitespace-only
lines are ignored.  LF (`\n`), CR (`\r`), and CRLF (`\r\n`) line
endings are accepted on every platform, both list files and standard
input.  CRLF counts as one line ending.  Line endings are not part of
filenames.  A final unterminated line is handled normally.

Use `-f -` (or `--file -`) to read a list from standard input:

    leadnum -f -

To process regular files below a directory, use `find(1)` to make a
filename list:

    find directory -type f -print | leadnum -f -

The file supplied to `-f` is opened with `fopen(3)`.  Therefore, a
symbolic link used as the list-file argument is followed to open the
list.  Symbolic links named inside the list are renamed as links, with
their targets left unchanged.

Duplicates are silently removed so each file is processed at most
once.

Positional filenames and filename-list entries are limited to 1024
entries before deduplication.  If the limit is exceeded, or if
memory allocation for the entry list fails, the program exits with
status `11` before any rename is attempted.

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

Path resolution applies `realpath(3)` to the directory part of each
path and then appends the original filename.  This resolves `.` and `..`
and dereferences intermediate directory links while preserving a final
symlink as the rename target.  Thus, alternate paths through a directory
symlink are deduplicated as one absolute pathname.

Symbolic links may be renamed just like regular files.  Their final
link component is not dereferenced or followed; the link itself is
renamed, and its target is retained unchanged.  For example, a link
named `3. link.txt` pointing to
`../5. realfile.txt` is renamed to
`3 link.txt`, while it continues to point to `../5. realfile.txt`.

Regular files and symbolic links are eligible for renaming.  Irrelevant
files, including special files such as device files and files marked
hidden by filesystem mode or attributes, are successfully skipped with
a warning for each file.
Dotfiles are considered, but do not match the leading-number syntax:
the leading `.` precedes any numeric part, so they are skipped with a
warning.

Files already in canonical form are successfully skipped with a warning.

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

Program messages are in English regardless of your locale or the system
locale.  They use British spelling and two spaces between sentences.
They prefer `licensing` where applicable.  When a noun is needed,
`license` may use that spelling with any capitalisation.  Pathnames and
other quoted user input remain unchanged.
This exception applies only to `license`, not generally to other words
ending in `-ense` or `-ence`.

An ASCII number followed immediately by an ordinal postfix is prose, not
a rename target.  For example, `3rd file.txt` is treated as prose.  An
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
list, or the list file itself.  If a filename cannot be decoded for
the platform's rename API, the program fails with status `42`.  A
numeric value too large to represent fails with status `34`, and a
non-existent file fails with status `2`.

Without `-k` or `--keep-going`, the program terminates at the first
error.  With either option, the remaining files are still handled.  If
different errors occur, the final exit status is the code of the first
error.  Warnings for successfully skipped irrelevant files do not affect
the exit status.

If the canonical destination is a symbolic link, `rename(3)` replaces
that link with the renamed source.  The destination link is removed, but
its target is not renamed or modified.  If the destination is a regular
file, it is not overwritten and the operation fails with status `13`.
Other existing destination types are not overwritten and fail with
status `1`.  Other errors from `rename(3)` also fail with status `1`.
Earlier successful renames are kept after any later failure; no rollback
is performed.

Display help, version information, or licensing text:

    leadnum --help
    leadnum --version
    leadnum --licence

Help takes precedence over version information, which takes precedence
over licensing text.  These options display information without
renaming files.  When invoked without arguments, `leadnum` prints the
help message and exits successfully, as if `-h` had been given.

Invalid options and invalid parameters for valid options print an error
message to standard error and exit with status `255`.  Informational
options take precedence over those errors, so no error is reported and
the program exits successfully when an informational option is given.

Combining positional arguments with `-f` prints an error message to
standard error and exits with status `22`.  Giving `-f` more than once
has the same result.

## Suggested platforms

The following systems are suggested initial platforms; compatibility has
not yet been verified:

* FreeBSD 14.4 or later.
* NetBSD 9.5 or later.
* OpenBSD 5.7 or later.
* Popular Linux distributions with kernel 4.18 or later.
* macOS Sonoma or later.
* Windows 10 or later.

Suggested Linux platforms include RHEL 8 or later, Debian 11 or later,
Ubuntu 22.04 or later, Arch Linux, and their descendants.  Debian and
Arch Linux families are planned to work with or without systemd.  These
suggestions do not limit compatibility with other distributions or
platforms.

The suggested processor architectures are x86_64 and aarch64.  The
program uses standard C17 and standard build tools, and may also run on
other suitable platforms.
Cygwin builds may require `cygwin1.dll` in addition to Windows system
DLLs.  Release-specific installation requirements are not yet available.

## Distribution

Releases will be provided primarily as source tarballs containing the
program source and documentation files.  Prebuilt distribution packages
for every suggested platform are out of scope.  Prebuilt binaries are
currently suggested for FreeBSD, NetBSD, OpenBSD, Linux using musl, and
macOS, on both x86_64 and aarch64.  Each prebuilt binary release will be
accompanied by documentation files.

## Further help

See [number syntax](docs/syntax.md) for the filename formats that the
program is intended to recognise.

A [draft section 1 manual page](man/man1/leadnum.1) is available as mdoc
source.  Once installed, it will be available with `man 1 leadnum` or
`man leadnum`.

## Planned make targets

GNU make is primarily assumed, but the Makefile will also work with BSD
make.  It will use only POSIX make features.  The build interface will
provide:

* `make help`: print the available targets.  This is the default target.
* `make build`: build the executable.
* `make clean`: remove the executable and intermediate build files.
* `make install`: build the executable and install the artifacts in the
  predefined installation location.
* `make test`: build the executable and run the integration and unit
  self-tests.
* `make dist`: create the source-distribution tarball.

## Contributing

Read [AGENTS.md](AGENTS.md) for contribution guidance.  Follow the
[document standards](.agents/skills/document-standards/SKILL.md),
[commit-message standards][commits], and
[attribution rules][attribution] when preparing changes.

## Licence

The project uses the 2-Clause BSD license.
See [LICENSE.txt](LICENSE.txt) for the full licensing text.

Copyright (c) 2026 Upperstream.

[commits]: .agents/skills/vcs-commit-message-standards/SKILL.md
[attribution]: .agents/skills/vcs-commit-message-attribution/SKILL.md
