# leadnum program specification

## Status and scope

This draft specification records requirements.  It does not treat
unanswered questions as settled design decisions.

The `leadnum` command-line tool renames files by converting the leading
numeric part of their filenames into a canonical format.
It does not modify file contents.

[Number syntax](syntax.md) is authoritative for acceptable filenames to
rename, number matching, and canonical output.  The canonical filename
consists of unpadded ASCII digits, one space (U+0020), and the unchanged
remainder of the filename.

For example:

    ③．third_section.txt -> 3 third_section.txt

A filename already in canonical form is successfully skipped with a
warning.  Files with no matching number prefix are also successfully
skipped with a warning.  The syntax document identifies forms that are
not rewritten.

## Programming language and build system

* Program name: `leadnum`.
* Language: C17.
* Build system: POSIX-compatible make.  GNU make is primarily assumed,
  and BSD make is also supported.
* CMake is not to be used.
* Autoconf and Automake must not be used.

The Makefile must use only features specified by POSIX.  Do not use GNU
make or BSD make extensions.  The same Makefile must work with both GNU
make and BSD make.

The Makefile must provide these targets:

* `help`: print the available make targets.  This is the default target.
* `build`: build the executable artifact.
* `clean`: remove the target executable and intermediate files created
  during the build.
* `install`: depend on `build` and copy the artifacts to the predefined
  installation location.
* `test`: depend on `build` and perform the self-test, composed of the
  integration tests and unit tests.
* `dist`: create the source-distribution tarball.

The self-test must include both integration tests and unit tests.  Unit
tests must use MinUnit ([project](https://github.com/siu/minunit)).
Integration tests must exercise the built executable through its public
interface.

## Coding standard

Source code and test code must follow the
[suckless coding style][style].
The project's explicit language and suggested-platform constraints take
precedence over the guide's C99 and POSIX recommendations: use C17
and preserve support for the suggested platforms, including native
Windows.  Do not assume POSIX facilities are available on every target.

Documentation follows the separate [document standards][doc-style],
including its 72-character prose limit rather than the coding guide's
79-character source-code limit.

[style]: https://suckless.org/coding_style/
[doc-style]: ../.agents/skills/document-standards/SKILL.md

## Suggested platforms

These are suggested initial development and testing platforms, not a
complete support boundary or a record of verified compatibility.  The
program uses standard C17 and standard build tools, so it is expected to
run on other suitable platforms as well.  The exact operating-system,
architecture, and compiler combinations still need to be defined.

### Operating systems

* FreeBSD 14.4 or later.
* NetBSD 9.5 or later.
* OpenBSD 5.7 or later.
* Popular Linux distributions with kernel 4.18 or later.
* macOS Sonoma or later.
* Windows 10 or later, including native Windows, Cygwin, and MSYS2
  environments.

### Linux distributions

Suggested Linux distribution coverage is:

* RHEL 8 or later and its descendants.
* Debian 11 or later and its descendants, with or without systemd.
* Ubuntu 22.04 or later and its descendants.
* Arch Linux and its descendants, with or without systemd.

The kernel 4.18 baseline applies to the suggested Linux platforms.  The
program must not require systemd.  This list does not limit
compatibility with other distributions or descendants.

### CPU architectures

* x86_64.
* aarch64.

### Compilers and linking

* BSD systems: the standard `cc` compiler.  FreeBSD, NetBSD, and
  OpenBSD require statically linked executables.
* Linux: GCC, statically linked against musl.
* macOS: Clang.  Static linking is preferred where feasible, but is
  not a mandatory requirement.
* Windows: GCC and Clang, with static linking.  Cygwin builds may depend
  on `cygwin1.dll` and Windows system DLLs.  Native Windows and MSYS2
  builds may depend only on Windows system DLLs; all other dependencies
  must be statically linked.

The assumed compiler version for each suggested platform is the version
distributed with, or preinstalled on, that platform.

The OpenBSD minimum version is 5.7, chosen for its support for ASLR
with statically linked executables.

## Deliverables

The project must provide:

* Program source code.
* A top-level user overview in `README.md`.
* Licensing text in `LICENSE.txt` (plain text, not Markdown).
* A section 1 manual page, as mandoc source and a formatted file.
* Test code.
* Informative files for coding agents.

The manual page must be accessible after installation through
`man 1 leadnum` or `man leadnum`.

## Distribution

The source-distribution tarball is the primary release artifact.  It
contains the program source and the project documentation files.
Prebuilt distribution packages for every suggested platform are out of
scope.  The currently suggested prebuilt binaries are for FreeBSD,
NetBSD, OpenBSD, Linux using musl, and macOS, on both x86_64 and
aarch64.  Each prebuilt binary release must be accompanied by the
documentation files.

## Command-line interface

### Selecting files

Parse command-line options with standard `getopt(3)` and explicit
handling for long options, following the short-option scanner and
custom `longopt()` dispatcher used by the `plm` shell script in the
`upperstream/playlist-manager` project.  See the
[source](https://github.com/upperstream/playlist-manager/blob/master/bin/plm).
Do not use BSD `getopt_long()` or another external long-option
parser.  The parser must dispatch recognised long option names
explicitly and report unrecognised options rather than passing them to
a separate long-option library.
Evaluate options before positional arguments, stopping at `--` or the
first positional argument that does not begin with a hyphen.  Do not
permute arguments to continue option parsing after positional inputs.
The `--` marker ends option parsing and is not itself a filename.
Subsequent arguments are positional filenames, even if they begin
with a hyphen.

The interface supports two mutually exclusive ways to select files:

* One or more filenames supplied as positional arguments.
* A file containing a list of filenames, supplied with the single
  `-f` or `--file` option.

Only one selection mode may be used in an invocation; positional
filenames and `-f` may not be combined.  The `-f` option may be given
at most once and may take `-` as its argument, meaning read the
filename list from standard input.

Silently deduplicate entries by absolute pathname, so that each
distinct file is processed at most once.  This applies to positional
arguments and `-f` lists.

### Entry list and its limit

Entries given as positional arguments or read from a filename list
grow in order of appearance in a dynamically allocated list.  The
list holds at most 1024 entries before deduplication.

If the list would grow beyond 1024 entries, or if dynamic memory
allocation fails, the program fails with exit status `11`.  The limit
and allocation are evaluated when the entry list is built, before the
rename operation begins; `-k` and `--keep-going` do not change this.

Once the list is built and within the limit, sort its entries by
absolute pathname in C locale byte order (that is, `strcmp` order).
Do not apply the current locale's collation.  Deduplicate the sorted
list: the sort order is deterministic, so duplicate pathnames are
adjacent and a single comparison against the preceding entry finds
them.  Process the remaining entries in that order.  The order is
independent of the locale.  Because absolute pathnames from one
directory share a prefix, entries from that directory sort into a
contiguous block.

### Filename-list format

A filename list is encoded in UTF-8.  Silently ignore one UTF-8 byte
order mark (BOM) at the start of the list.  The list is line-terminated,
with one filename per non-comment line.  Each such line specifies one
file to rename.  A line whose first character is `#` is a comment line
and is ignored; leading whitespace does not make a comment line.  Empty
lines and lines consisting only of whitespace are silently ignored.
Accept LF (`\n`), CR (`\r`), and CRLF (`\r\n`) as line terminators
on every platform.  Treat CRLF as one terminator, not two; it must not
create an extra empty record.  Terminators are not part of filenames.
This applies to both list files and standard input read through `-f -`.
A final line without a terminator is handled as a normal input line.
The file named by `-f` is opened with `fopen(3)`; consequently, a
symbolic link supplied as the `-f` argument is dereferenced for opening
the list, while symbolic links named by entries in the list remain
rename targets in their own right.

### Paths and duplicate identification

Input paths may be absolute or relative.  Resolve relative paths
against the current working directory at program invocation, normally
the invoking shell's working directory, not the executable's directory.
This applies to positional arguments, filename-list paths, and entries
read from filename lists.  Relative entries in a filename list are not
based on the directory containing that list.

Identify duplicates by absolute pathname.  Convert relative paths to
absolute form before comparing them.  Compare pathnames as if the
filesystem were case-sensitive; do not detect or adapt to its actual
case-sensitivity.  Names differing only in case remain distinct.

All suggested platforms provide `realpath(3)` in their standard C
library.  Resolve each pathname with `realpath(3)` on its directory
part, then append the original basename.
This resolves the directory part, including `.` and `..` components and
dereferencing any symbolic links in intermediate directory components.
It preserves a final symbolic-link basename as the rename target.
Consequently, pathnames that differ only through an intermediate
directory symlink resolve to the same absolute pathname and are
deduplicated.  Retain case-sensitive comparison regardless of the
platform's filesystem behaviour.

Deduplication is pathname-based, not based on filesystem object
identity.  Different absolute pathnames are not merged merely because
they refer to the same file, including hard links.  Do not dereference
the final symbolic link during file selection.  The `-f` list source is
an exception: open it with `fopen(3)`, which follows a symbolic link
supplied as the list-file argument.  Renaming a symbolic link operates
on the supplied pathname and never on its target.

### Eligible files

Regular files and symbolic links are eligible for renaming.  When a
symbolic link is renamed, operate on the link itself and retain its link
target unchanged.  For example, a link named
`3. link.txt` pointing to `../5. realfile.txt` is renamed to
`3 link.txt`, while its target remains `../5. realfile.txt`.

Irrelevant files are successfully skipped with one warning for each
file.  Irrelevant files include special files, including device files,
files marked hidden by filesystem mode or attributes, files already in
canonical form, and files with no matching number prefix.  Directories
are not renamed as files.
A name that refers to a directory rather than a regular file fails
with status `21`: a positional argument, a filename-list entry, or
the list file given to `-f` that is itself a directory.

A leading dot alone does not exclude a file from consideration.
However, dotfiles do not match the leading-number syntax because the
dot precedes the numeric part, so they are successfully skipped with a
warning.

### Rename collisions and partial completion

If the canonical destination exists as a symbolic link, `rename(3)`
replaces that directory entry with the source.  The destination link is
thereby removed; its target is neither renamed nor modified.  Do not
remove the link target.

If the canonical destination exists as a regular file, do not overwrite
it.  The rename fails with status `13`.  Any other error reported by
`rename(3)` fails with status `1`.  A file already in canonical form is
still handled as a skip under the rule above, not as a destination
collision.

If the canonical destination exists as neither a regular file nor a
symbolic link, do not overwrite it; fail with status `1` without calling
`rename(3)`.

If two distinct inputs produce the same destination pathname, the
result depends on the type left by the first successful rename.  A
regular file prevents the second rename with status `13`; a symbolic
link is replaced by the second rename under the rule above.

Successful renames remain in place if a later operation fails.
No rollback is performed during an invocation.  This applies both
with and without `--keep-going`.

### Successful and verbose output

A completed rename prints nothing by default.  With `-v` or
`--verbose`, print one line to standard output for each completed
rename:

    renamed: "old" -> "new"

Here, `old` is the pathname as supplied by the user.  The `new` pathname
retains the supplied directory spelling and replaces only the final
filename with its canonical form.  Neither field uses the resolved
absolute pathname.  Files that are skipped, including files already in
canonical form, do not produce this verbose line.  Their required
warning behaviour is unchanged.  No other successful-operation output
is produced.

Every error diagnostic has this general format:

    leadnum: ERROR: message

Send every error diagnostic to standard error.

Every warning diagnostic has this general format:

    leadnum: WARN: message

Send every warning diagnostic to standard error.

Here, `message` is descriptive and actionable.  It must identify the
condition clearly enough for the user to understand what happened and
what action, if any, should be taken next.  Include the affected
pathname or option when it is needed to identify the problem.

Whenever an error, warning, or successful-operation message includes a
pathname, print it as supplied by the user.  Do not substitute the
resolved absolute pathname used internally for sorting, deduplication,
and file operations.

All program-generated messages are in English, regardless of the user's
locale or the system locale.  Use British spelling and two spaces
between sentences in the same message.  Prefer `licensing` where
applicable.  When a noun is needed, `license` may use that spelling,
with any capitalisation.  These language rules do not alter
user-supplied pathnames or other quoted user input.
The `license` exception applies only to that word.  It does not create a
general exception for other words ending in `-ense` or `-ence`.

Irrelevant files produce warnings regardless of whether verbose output
is enabled.

Specific diagnostic text and filename escaping in output remain to be
defined.

### Processing errors and exit statuses

The specified exit statuses are:

* `0`: all specified files were handled successfully.
* `1`: an error from `rename(3)`, or an existing destination that is
  neither a regular file nor a symbolic link.
* `2`: a failure to locate a specified file.
* `11`: the entry list exceeds the 1024-entry limit, or dynamic memory
  allocation for it fails.
* `13`: the canonical destination already exists as a regular file.
* `21`: a specified name (a positional argument, a filename-list
  entry, or the `-f` list file) names a directory rather than a
  regular file.
* `22`: positional arguments and `-f` are combined in one invocation,
  or `-f` is given more than once.
* `34`: a numeric value in a filename is too large to be represented.
* `42`: decoding of a filename for the platform's rename API fails.
* `255`: an invalid option or invalid parameter for a valid option was
  supplied.

A specified name that names a directory rather than a regular file
fails with status `21`.  This covers positional arguments,
filename-list entries, and a list file given to `-f` that is itself
a directory.  Filename decoding depends on the platform's rename API;
if converting a
filename for that API fails, the program fails with status `42`.
If a numeric value in a filename is too large to be represented, the
program fails with status `34`.

Before calling `rename(3)`, identify the existing canonical destination
without dereferencing its final symbolic-link component.  An existing
regular-file destination fails with status `13`.  An existing symbolic
link may be replaced by `rename(3)`.  Any other existing destination
type fails with status `1` without being overwritten.  If `rename(3)`
reports any error, the operation fails with status `1`.

A specified file that does not exist fails with status `2`.

Without `-k` or `--keep-going`, normal file processing terminates at the
first error and returns that error's status.  With either option,
processing continues after errors so that all specified files are
attempted.  The final exit status is the code of the first error
encountered, even when later errors have different codes.  Warnings for
successfully skipped irrelevant files do not affect the exit status.
Status `11` is reported before the rename operation begins and cannot be
continued with `-k` or `--keep-going`.  Earlier successful renames are
never rolled back.

### Informational options

The following options print information and exit with status `0`:

* `-h`, `-H`, `--help`: help text.
* `-V`, `--version`: version information.
* `-L`, `--licence`, `--license`: licensing text.

Precedence is help, then version, then licence, then normal file
processing.  Help ignores all other command-line parameters.
This precedence applies to recognised options, not to positional
filenames after option parsing has stopped.
Version takes precedence over licence and normal processing; licence
takes precedence over normal processing.

If the program is invoked without arguments, it prints the help message
and exits with status `0`, as if `-h` had been given.  Invalid options
and invalid parameters for valid options print an error message to
standard error and exit with status `255`.  Informational options take
precedence over invalid options and invalid option parameters.  If an
informational option is present, no such error is reported and the
program exits with status `0`, using the precedence above.

If positional arguments and `-f` are combined, the program prints an
error message to standard error and exits with status `22`.  Giving
`-f` more than once has the same result.

The manual page must include this example for processing regular files
below a directory with `find(1)`:

    find directory -type f -print | leadnum -f -

## Licensing

The program is provided under the 2-Clause BSD license in
[LICENSE.txt](../LICENSE.txt).  The supplied copyright notice is
Copyright (c) 2026 Upperstream.  Retain the supplied plain-text licence
as the authoritative licensing text.

## Open decisions

These questions are not additional requirements.  Resolve them with
the project owner before implementing the affected behaviour.

### Errors and skipped files

* Define the specific diagnostic text and how quotes, control
  characters, and other ambiguous filename bytes are escaped in output.

### Packaging and support

* Define the release process for the suggested prebuilt binaries.
* Define the source-tarball filename, contents, and reproducibility
  requirements.
* Establish the feasible extent of static linking on macOS and
  document any required dynamic dependencies.
* Verify that Cygwin builds have no dynamic dependencies other than
  `cygwin1.dll` and Windows system DLLs, and that native Windows and
  MSYS2 builds have no dynamic dependencies other than Windows system
  DLLs.
* Define build, test, installation, and manual-formatting commands.
* Define version numbering and the required version-output contents.

