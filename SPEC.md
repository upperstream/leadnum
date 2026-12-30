# leadnum program specification

## Status and scope

This draft specification records requirements for developers.  It does
not treat unanswered questions as settled design decisions.

The `leadnum` command-line tool renames files by converting the leading
numeric part of their filenames into a canonical format.
It does not modify file contents.

[Number syntax](docs/syntax.md) is authoritative for acceptable
filenames to rename, number matching, and canonical output.
The canonical filename consists of a canonical numeric form, one space
(U+0020), and the unchanged remainder of the filename.
That numeric form uses unpadded ASCII digits for each digit run and
retains ASCII decimal full stops and range hyphens.

For example:

    ③．third_section.txt -> 3 third_section.txt
    (3-5) articles.txt -> 3-5 articles.txt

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
* `build`: depend on `test-unit` and build the executable artifact.
* `clean`: remove the target executable and intermediate files created
  during the build.
* `install`: copy the already built artifacts to the predefined
  installation location.  This target does not depend on `build`.
* `test-unit`: build and run the unit tests.  The `ut` target is an
  alias.
* `test-integration`: depend on `build` and run the integration tests
  against the built executable.  The `it` target is an alias.
* `test`: depend on `test-unit` and `test-integration` and perform the
  complete self-test.
* `man`: format the manual page as plain text using mandoc.
* `dist`: create the source-distribution tarball.

The self-test must include both integration tests and unit tests.
Because `build` depends on `test-unit`, every build runs the unit tests
first, and a unit-test failure prevents the executable from being
built.  The integration tests require the built executable.  Unit
tests must use MinUnit ([project](https://github.com/siu/minunit)).
Integration tests must exercise the built executable through its public
interface.

Write the integration tests as POSIX shell scripts that use only
POSIX shell features and POSIX utilities with their specified options.
Do not use Bash or other shell extensions, or utility extensions.
Run the scripts from the `test-integration` target with `sh`.  Create
rename fixtures only in disposable directories created by the tests.
Fixtures that POSIX utilities cannot create or inspect remain an open
decision.

### Build command contract

The intended commands are:

    make
    make build
    make test-unit
    make test-integration
    make test
    make man
    make install
    make clean
    make dist

Invocation without a target prints help; it does not build the
program.  The `build` target runs the unit tests, then builds the
executable.  The `test-unit` target runs the unit tests alone, and the
`test-integration` target builds the executable and runs the
integration tests.  The `test` target runs both.  The `ut` and `it`
targets are aliases of `test-unit` and `test-integration`.  The
`install` target installs the executable and documentation.  The
`clean` target removes build products without removing supplied source
files.

The `install` target must not compile, link, or run tests, so that a
privileged installation, such as one run with `sudo` or `doas`, never
builds or tests as the privileged user.  If the executable is missing
or out of date, fail with an error that tells the user to run
`make build` first.  The intended sequence is `make build` as an
ordinary user, followed by `make install` with whatever privileges the
installation directories require.
The `dist` target creates the source archive.  Installation locations
and the source-archive and prebuilt-release contracts are specified
below.  The exact distribution manifest remains a separate decision.

These commands define the required interface, not verified build or
installation procedures.  Implement and exercise the targets before
describing them as available user instructions.  Verify the same
Makefile with GNU make and BSD make.

Support `CC`, `CPPFLAGS`, `CFLAGS`, `LDFLAGS`, and `LDLIBS` through
make command-line assignments.  Keep required C17 language-mode and
platform-linking settings separate from user-supplied flags.  Ordinary
flag overrides must not silently remove those requirements.  Apply
the compiler, runtime, and linking policies specified below.

### Offline builds and test dependencies

Build, test, and installation must not download dependencies.  Source
releases must contain everything needed for those operations apart
from the documented compiler and build utilities.  Do not require
Git access, a dependency download, or a separately installed MinUnit
to run the tests from a source release.

Vendor the MinUnit project's `minunit.h`, pinned to an exact upstream
commit.  Record its upstream origin and commit, and preserve its
embedded MIT license notice.  Include the vendored header and its
provenance in source releases.  MinUnit is a test-only dependency;
do not incorporate it into the installed executable.  Verify its
timer code and any test-only link requirements on each target.
Selecting and incorporating the pinned revision remains implementation
work, not evidence that the test suite has been verified.

### Manual formatting

Use mandoc to generate the required plain-text manual with `make man`.
Write the generated manual to `man/leadnum.1.txt` and include it in
source releases.  Ordinary builds, tests, and installation must use
the supplied material without requiring mandoc or regenerating the
manual.  Manual regeneration and release preparation require mandoc.
The `clean` target must preserve formatted documentation supplied as
part of a release.

### Installation layout

Use these make variables and defaults:

    PREFIX = /usr/local
    BINDIR = $(PREFIX)/bin
    DATADIR = $(PREFIX)/share
    MANDIR = $(DATADIR)/man
    DOCDIR = $(DATADIR)/doc/leadnum
    DESTDIR =

Allow each directory variable to be overridden on the make command
line.  Install the following artifacts:

* The executable in `$(BINDIR)`, named `leadnum` or `leadnum.exe` on
  Windows targets, including Cygwin.  Strip the installed copy only;
  leave the built executable in the source tree unchanged.
* The mandoc source as `$(MANDIR)/man1/leadnum.1`.  Update the
  manual-page database after installing the manual, unless
  `DESTDIR` is set.  Try `mandb`, `makewhatis`,
  `/usr/libexec/makewhatis`, and `makemandb` in that order until one
  succeeds; warn and continue if none exists or all attempts fail.
* The formatted plain-text manual as `$(DOCDIR)/leadnum.1.txt`, with
  `README.md`, `LICENSE.txt`, and every file in `docs/` also in
  `$(DOCDIR)` directly, without a `docs/` subdirectory.  For
  example, `docs/diagnostics.md` installs as
  `$(DOCDIR)/diagnostics.md`.  Preserve documentation contents.

The `DESTDIR` variable is empty by default.  Prepend it to installation
destinations only, so that packagers can stage a complete installation.
Do not embed the staging path in the executable.  Create missing
installation directories.  Where supported, use mode `755` for
directories and executables and `644` for documentation.  Do not
invoke privilege-elevation tools automatically.

On Windows, installation paths are interpreted by the MSYS2 or Cygwin
build shell.  They do not designate a hard-coded Program Files
location.  Native Windows binary archives must remain separately
extractable without either build environment.  This installation
layout is a requirement, not a verified installation procedure.

## Coding standard

Source code and test code must follow the
[suckless coding style][style].
The project's explicit language and suggested-platform constraints take
precedence over the guide's C99 and POSIX recommendations: use C17
and preserve support for the suggested platforms, including native
Windows.  Do not assume POSIX facilities are available on every target.

Use lower-case `snake_case` for project-defined C identifiers, including
function, variable, type, and member names.  Use upper-case `SNAKE_CASE`
for macro names.  Separate words with underscores; single-word names
need no underscore.  Preserve externally specified identifiers, such as
standard-library names and feature-test macros.  These naming rules
take precedence over the coding guide's naming recommendations.
Rename existing identifiers that do not follow these rules.

Declare each variable with an initialiser in its own declaration.  A
declaration may group variables only when none has an initialiser.

Documentation follows the separate [document standards][doc-style],
including its 72-character prose limit rather than the coding guide's
79-character source-code limit.

[style]: https://suckless.org/coding_style/
[doc-style]: .agents/skills/document-standards/SKILL.md

## Intended platform support

The following combinations define the initial intended support
matrix.  These are settled development and testing targets, not a
record of verified compatibility.  Other combinations may work, but
are additional compatibility targets rather than part of this matrix.

### Initial support matrix

| Runtime target | Architectures | Compiler | C runtime |
| --- | --- | --- | --- |
| FreeBSD 14.4 or later | x86_64, aarch64 | Base `cc` (Clang) | System libc |
| NetBSD 10.0 or later | x86_64, aarch64 | Base `cc` (GCC) | System libc |
| OpenBSD 6.4 or later | x86_64, aarch64 | Base `cc` (Clang) | System libc |
| Linux kernel 4.18 or later | x86_64, aarch64 | GCC targeting musl | musl |
| macOS Sonoma or later | x86_64, aarch64 | Apple Clang | `libSystem` |
| Native Windows 10 version 1809 or later | x86_64 | MSYS2 MinGW-w64 GCC and Clang | UCRT |
| Native Windows 10 version 1809 or later | aarch64 | MSYS2 MinGW-w64 Clang | UCRT |
| Cygwin on Windows 10 version 1809 or later | x86_64 | Cygwin GCC | Cygwin runtime |

MSYS2 is a build environment for native Windows executables, not a
separate runtime target.  The compiler environments and permitted
dynamic dependencies are specified below.

### Linux distributions

Initial Linux distribution coverage is:

* RHEL 8 or later and its descendants.
* Debian 11 or later and its descendants, with or without systemd.
* Ubuntu 22.04 or later and its descendants.
* Arch Linux and its descendants, with or without systemd.

The kernel 4.18 baseline applies to these Linux targets.  RHEL,
Debian, and Ubuntu coverage includes x86_64 and aarch64.  Official
Arch Linux coverage is x86_64; aarch64 derivatives remain additional
compatibility targets.  Alternate-init Arch-family coverage refers
to derivatives, not a claim that official Arch supports other init
systems.  The program must not require systemd.

Use musl-targeting GCC toolchains rather than assuming that each
distribution's default GCC links against musl.  These distribution
targets do not introduce a separate glibc-linked build variant.

### Compilers and linking

* BSD systems: the standard `cc` compiler.  FreeBSD, NetBSD, and
  OpenBSD require statically linked executables.
* Linux: GCC, statically linked against musl.
* macOS: Apple Clang.  Dynamically link Apple system libraries,
  normally `libSystem` and its system dependencies.  Statically link
  all non-system dependencies, including any compiler support
  libraries.  Fully static executables are not a supported build goal.
* Native Windows: MinGW-w64 GCC and Clang on x86_64, and MinGW-w64
  Clang on aarch64.  Native builds may depend only on Windows system
  DLLs, including the built-in Universal C Runtime (UCRT); all other
  dependencies, including any compiler support libraries, must be
  statically linked.
* Cygwin: GCC on x86_64 only.  Builds may depend on `cygwin1.dll` and
  Windows system DLLs; all other dependencies, including any compiler
  support libraries, must be statically linked.

Use the BSD base-system compilers.  Elsewhere, use C17-capable
versions of the toolchains named in the matrix.  Do not freeze
untested package versions as compatibility requirements.  Record the
exact operating-system, architecture, compiler, SDK, and runtime-library
versions with each verified build.  The matrix does not assert that
every release of a named toolchain has been tested or will work.

The NetBSD and OpenBSD minima require a C17-capable base-system `cc`
on x86_64 and aarch64.  NetBSD 10.0 provides GCC 10.5, and OpenBSD 6.4
provides Clang 6.0.  Do not retain older runtime targets through
non-base compiler exceptions.  These are intended compatibility
minima, not recommendations to use obsolete operating-system releases
or claims of verified program support.

### Dynamic dependency policy and verification

Apple supports static libraries but does not support
[fully static macOS executables][apple-static].  Link project and
third-party libraries statically, while retaining the dynamic Apple
system-library dependencies specified above.

The [UCRT is a Windows operating-system component][windows-ucrt] on
Windows 10 and later.  Its built-in DLLs are permitted system
dependencies, not an exception for third-party runtime DLLs.
Native Windows executables must not require separately installed
compiler runtime DLLs.  Cygwin retains its additional `cygwin1.dll`
allowance; all other non-system dependencies must be static.

These rules define permitted dependencies, not verified dependency
lists.  Inspect the actual executable and its direct and transitive
dynamic dependencies before declaring a build compliant.  Check
each architecture and toolchain variant separately.  MSYS2 build-tool
dependencies do not grant additional runtime allowances to the
native executable.

[apple-static]: https://developer.apple.com/library/archive/qa/qa1118/_index.html
[windows-ucrt]: https://learn.microsoft.com/en-us/cpp/windows/universal-crt-deployment

### Native Windows build environment

Use MSYS2 to provide the shell, make, and build utilities for native
Windows builds.  Use the UCRT64 environment for x86_64 GCC builds,
CLANG64 for x86_64 Clang builds, and CLANGARM64 for aarch64 Clang
builds.  The Makefile remains limited to POSIX make features and
must work with GNU make and BSD make as specified above.

Do not use the MSYS-runtime compiler to build the native executable.
MSYS2 build tools may depend on `msys-2.0.dll`, but the resulting
`leadnum` executable must not.  Native executables must run without
MSYS2 or Cygwin installed.  Cygwin executables are a separate variant
and retain their permitted `cygwin1.dll` dependency.

Build-host requirements are distinct from runtime targets.  The
[MSYS2 CLANGARM64 environment][msys2-arm64] requires Windows 11 ARM64;
Windows 10 version 1809 or later on aarch64 remains an intended
runtime target, not a claim that this build environment runs there.
Record exact toolchain versions with verified builds as specified
above.  Minimum-runtime compatibility and destination-symbolic-link
replacement still require native verification.

[msys2-arm64]: https://www.msys2.org/docs/arm64/

### Platform adapters

Keep number matching, canonicalisation, entry ordering, and processing
policy in shared C17 code.  Isolate platform-specific argument
conversion and filesystem operations in thin adapters rather than
introducing a general POSIX-emulation layer for native Windows.
Cygwin uses its POSIX interfaces, not the native Windows backend,
apart from the Windows hidden-attribute inspection required below.

Use the platform's `getopt(3)` short-option scanner, including the
MinGW-w64 implementation on native Windows.  Retain the explicit
long-option dispatcher and non-permuting behaviour specified below.
Do not introduce `getopt_long()` or a separate long-option library.
This choice does not settle the remaining command-line syntax or
informational-option precedence implementation questions.

On native Windows, obtain UTF-16 arguments through a wide-character
entry point and convert them to the UTF-8 representation used by the
shared logic.  Convert operation paths to UTF-16 and use explicit
wide-character filesystem APIs, not locale-dependent narrow APIs.
Retain the supplied pathname spelling for output.  Use a
wide-character list-file open operation, such as `_wfopen`, with the
same final-symlink-following behaviour as `fopen(3)`.  Reject malformed
UTF-16, including unpaired surrogates, rather than replacing malformed
sequences during conversion.  Apply the pathname-encoding rules below,
including informational-option precedence and deferred validation.

Resolve parent directories with `realpath(3)` on POSIX platforms.
On native Windows, open the parent with `CreateFileW` and
`FILE_FLAG_BACKUP_SEMANTICS`, following intermediate directory links,
then obtain its resolved pathname with `GetFinalPathNameByHandleW`.
Do not use `FILE_FLAG_OPEN_REPARSE_POINT` for this parent-resolution
handle.  Append the unchanged original basename after resolving the
parent; never resolve the final symlink as part of this operation.

Use native Windows pathname interpretation, including its handling of
dot components, separators, drive syntax, and intermediate junctions.
Do not emulate POSIX component-by-component resolution on Windows.
In particular, a path containing a junction followed by `..` need
not have the same interpretation as a POSIX directory-symlink path.
Compare resolved Windows pathnames as UTF-8 byte strings using the
same case-sensitive ordering and deduplication rules as other targets.

Use non-following metadata inspection, normally `lstat(2)`, on POSIX
platforms.  On native Windows, open an entry with
`FILE_FLAG_OPEN_REPARSE_POINT` and `FILE_FLAG_BACKUP_SEMANTICS` and
inspect its attributes and reparse tag, for example through
`GetFileInformationByHandleEx` with `FileAttributeTagInfo`.
Recognise symbolic-link tags before treating the directory attribute
as an ordinary directory.  Both file and directory symlinks are
links, including broken links.  Do not classify every reparse point
as a symbolic link, and never use target attributes for hiddenness.

Use `rename(3)` on POSIX platforms and a native single-operation
rename backend on native Windows.  The native backend must operate
on the source entry itself; a source handle must be opened without
following a final symlink.  Do not recreate the link or change its
stored target.  The destination pre-checks, status rules, and ban on
delete-then-rename apply to both backends.  References to `rename(3)`
below also denote this native equivalent on Windows.  Native tests
must establish the usable API variants and replacement cases; this
adapter design is not evidence of verified platform compatibility.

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

### Source archive

Name the source-distribution archive `leadnum-<version>.tar.gz`.
It must contain one top-level directory named `leadnum-<version>`.
The version-numbering policy remains a separate decision.

Use a top-level, version-controlled `DISTFILES` manifest rather than
archiving the working directory indiscriminately.  List explicit
relative filenames, one per line, including `DISTFILES` itself.
Do not use wildcards or recursive directory entries.  Reject duplicate
entries, absolute paths, parent-directory traversal, and missing files.
Archive only listed files and their necessary parent directories,
not unrelated working-tree files.  Include:

* The Makefile, program sources and headers, and required generators.
* Tests and fixtures, and the vendored MinUnit header and provenance.
* Manual source and the formatted plain-text manual.
* `README.md`, `LICENSE.txt`, `SPEC.md`, and the user documentation in
  `docs/`.
* `AGENTS.md` and its referenced local skills.
* Generated source required for an ordinary offline build.
* `DISTFILES`, `VERSION`, and `RELEASE-EPOCH`.

Exclude executables, object files, test results, Git metadata,
editor and container configuration, caches, and development TODOs.
The complete `DISTFILES` listing must be selected and reviewed once
the implementation and release files exist, before treating
source-distribution contents as fully defined.  Do not create a
placeholder listing and describe it as a complete source distribution.

### Release metadata files

Use a top-level plain-text `VERSION` file containing the release
version on one non-empty line.  The current version is `0.1.0`.
Do not change it without an explicit request from the project owner.
The policy for numbering future versions remains a separate decision.

Generate `src/version.h` from `VERSION` with `tools/version.awk`,
validating the input and escaping it as a C string.  Compile that
string into the executable; do not read a version file at runtime.
The Makefile must track both generator and input dependencies, and
publish the header only after successful generation through a
temporary file.  Include the generated header in source releases.
Do not derive the version from Git or embed the build time, hostname,
or local pathname.

Use a top-level plain-text `RELEASE-EPOCH` file containing the release
timestamp as an integer number of seconds since the Unix epoch.
Include it in the source archive and use it for archive timestamp
normalisation.  Do not substitute the current time when recreating
an existing release.  These files provide release inputs without
requiring Git or embedding release data in the Makefile.

### Source-archive reproducibility

Fix archive entry ordering, ownership, permissions, and timestamps.
Suppress variable gzip header metadata.  Record the release timestamp
in `RELEASE-EPOCH` as specified above, so that recreating the archive
does not require Git access.

Require byte-identical archives for identical release inputs using
the same documented release-tool versions.  Do not promise identical
compressed bytes across arbitrary tool versions.

Use GNU tar and GNU gzip for `make dist` and release preparation.
Record their exact versions with each release.  These are
archive-production dependencies, not requirements for ordinary builds,
tests, or installation from a source release.  Consumers may extract
the archive with another compatible tool.  The Makefile must still
use only POSIX make features; selecting GNU archive tools does not
permit GNU make extensions.  The exact archiving recipe and its
reproducibility remain to be implemented and verified.

Before releasing a source archive, extract it into a fresh directory,
then build, test, and stage an installation offline.  Check archive
contents against the distribution manifest.  Repeat archive creation
and compare checksums to verify reproducibility.  These are required
release checks, not claims that a source release has been produced
or verified.

### Prebuilt binary releases

Build published prebuilt binaries from the verified source tarball
associated with an immutable release tag.  Do not build published
binaries from an arbitrary working tree.  Retain the suggested
FreeBSD, NetBSD, OpenBSD, Linux-musl, and macOS variants for x86_64
and aarch64.  Windows build support does not itself add Windows
artifacts to this release scope.

Publish only variants that pass verification.  Identify missing
variants explicitly rather than describing them as tested.  Missing
binary variants must not block publication of a verified source
release.

For each binary variant, run unit and integration tests on the target
operating system and architecture.  Use disposable rename fixtures.
Audit actual dynamic dependencies against the linking policy.  Test
the advertised minimum runtime before claiming compatibility with it;
a successful build on a newer operating system is not sufficient.

Name each binary archive
`leadnum-<version>-<os>-<arch>.tar.gz`, with a matching top-level
directory.  Use `linux-musl` as the Linux OS label.  Include:

* The executable.
* `README.md` and `LICENSE.txt`.
* Manual source and the formatted plain-text manual.
* A build report recording the source checksum, toolchain, build
  flags, operating-system, SDK, and runtime versions, dependency
  audit, and test results.

Publish the source tarball and verified binary archives together
with a `SHA256SUMS` file.  Verify the uploaded assets against those
checksums.  Never replace an existing release asset silently;
corrections require a new release identifier.

These requirements define the release process, not evidence that
any binary has been built, tested, or published.  Signing policy and
publishing automation remain separate open decisions.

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
Use non-permuting `getopt(3)` behaviour for all options, including
informational options.  Recognised long options behave as their
mapped short options, with the same effects and option-prefix
boundaries.  Their value syntax differs as specified below.
Do not scan long options separately after positional inputs.

Parse options in input order until the first positional argument or
an unconsumed `--` is encountered.  A lone `-` is a positional
argument.  A `--` encountered as the end-of-options marker is not
itself a filename.  After parsing stops, every remaining argument is
a positional filename, including `--help`, short-option clusters,
and any later `--`.  Do not permute arguments or resume option parsing.

Clustered short options follow `getopt(3)` rules.  An option taking
a value consumes the rest of its cluster, or the next argument if
the cluster has no remaining characters.  Thus, `-fh` selects a list
file named `h`, while `-f --help` selects a list file named `--help`;
neither requests help.  A value consumed by an option is not an
end-of-options marker, a positional filename, or another option.

For a long option that takes a value, require `=` between the option
name and its value within one argument.  Split at the first `=`;
any later `=` is part of the value.  Accept `--file=filenames.txt`
and `--file=-`, but not `--file filenames.txt`.  A bare `--file`
is missing its required value and does not consume the next argument.
Report this as an invalid option parameter with status `255`, subject
to informational-option precedence.  Short options retain their
`getopt(3)` value syntax: both `-ffilenames.txt` and
`-f filenames.txt` are accepted.

Match long-option names exactly; do not accept abbreviations.
Reject an empty value in `--file=`.  Options taking no value reject
any `=` suffix, including an empty one: neither `--help=yes` nor
`--help=` is a help request.  Unrecognised names are invalid options;
empty or unexpected values are invalid option parameters.  These
errors have status `255`, subject to precedence from valid
informational options recognised elsewhere in the option prefix.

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

If the list would grow beyond 1024 entries, the program fails with
exit status `7`, based on `E2BIG`.  If dynamic memory allocation for
the list fails, it fails with status `12`, based on `ENOMEM`.
The limit and allocation are evaluated when the entry list is built,
before the rename operation begins; `-k` and `--keep-going` do not
change this.
Allocation failure elsewhere is also fatal, as specified under
Processing errors and exit statuses.  The final exit status retains
any earlier recorded error.

Once the list is built and within the limit, validate each pathname's
encoding and resolve its parent directory in input order, as specified
under Pathname encoding and Paths and duplicate identification.
A resolution failure uses the cause-based status rules below.
Without `-k` or `--keep-going`, the first such failure ends the
invocation: no sorting,
deduplication, or rename is performed.  With either option,
remaining entries are still resolved, the first error is
remembered, and only successfully resolved entries proceed.
Failed paths are not compared for duplicates.  They still count
toward the 1024-entry limit, because that limit is applied when
the list is built.

Then sort the successfully resolved entries by absolute pathname
in C locale byte order (that is, `strcmp` order).
When two entries have the same absolute pathname, the original
input index is the tiebreaker, so the earlier entry precedes the
later one.  Do not apply the current locale's collation.
Deduplicate the sorted list: duplicate absolute pathnames are
adjacent, and a single comparison against the preceding entry
finds them.  Keep the first of each such run, which is the
spelling that appeared first in the input.  That surviving
spelling is used in messages and as the directory spelling of
the destination pathname.  Process the remaining entries in that
order.  The order is independent of the locale.  Because absolute
pathnames from one directory share a prefix, entries from that
directory sort into a contiguous block.

### Filename-list format

A filename list is encoded in UTF-8.  Silently ignore one UTF-8 byte
order mark (BOM) at the start of the list.  The list is line-terminated,
with one filename per non-comment line.  Each such line specifies one
file to rename.  A line whose first character is `#` is a comment line
and is ignored; leading whitespace does not make a comment line.  Empty
lines and lines consisting only of whitespace are silently ignored.
The only whitespace characters for this purpose are ASCII space
(U+0020) and horizontal tab (U+0009).  NO-BREAK SPACE (U+00A0) and
IDEOGRAPHIC SPACE (U+3000) are filename content, not list-line
whitespace.
If `-f` is given, no error has occurred, and no usable entries remain
after these ignores, including an empty list file or immediate end
of file on `-f -`, the program exits with status `0`.  No file is
renamed and no warning is printed.  This is distinct from invocation
with no arguments, which prints help.
Accept LF (`\n`), CR (`\r`), and CRLF (`\r\n`) as line terminators
on every platform.  Treat CRLF as one terminator, not two; it must not
create an extra empty record.  Terminators are not part of filenames.
This applies to both list files and standard input read through `-f -`.
A final line without a terminator is handled as a normal input line.

Each line is checked before it is classified as a comment, a
blank line, or an entry.  The line excluding its terminator must
be well-formed UTF-8, must not contain a NUL byte, and must not
be longer than 4096 bytes.  A line that fails any of these checks
is an error, not an entry, and does not count toward the
1024-entry limit.  Without `-k` or `--keep-going`, the first such
line ends the invocation: no further lines are read and no file
is renamed.  With either option, that line is skipped, remaining
lines are still read, and the first error is remembered.
Malformed UTF-8 has status `42`, based on `EILSEQ`.  An embedded
NUL byte has status `22`, based on `EINVAL`.  A line exceeding
4096 bytes excluding its terminator has status `38`, based on
`ENAMETOOLONG`.  Remembered errors still determine the final status
if every line is discarded and no entries remain to rename.
For a completed record violating more than one check, select excessive
length first, otherwise an embedded NUL byte, otherwise malformed
UTF-8.  Emit one diagnostic for that record.  With `-k` or
`--keep-going`, consume the rest of an overlong record before moving
to the next record.
The file named by `-f` is opened with `fopen(3)`, or its wide-character
native Windows adapter.  Consequently, a symbolic link supplied as the
`-f` argument is dereferenced for opening the list, while symbolic
links named by entries in the list remain rename targets in their own
right.

A failure to open or read the filename list is fatal, including when
reading standard input through `-f -`.  Stop the invocation even with
`-k` or `--keep-going`; do not rename entries collected from a
partially read list.  Report the failure using its cause-based status,
but retain an earlier recorded error as the final exit status.

### Pathname encoding

Require every supplied pathname on POSIX platforms, including Cygwin,
to be well-formed UTF-8.  This includes positional filenames and the
list-file pathname; filename-list contents already require UTF-8.
Legal POSIX filenames containing non-UTF-8 bytes are not supported.
On native Windows, require filename arguments to be well-formed
UTF-16 and reject unpaired surrogates.  Do not replace or repair
malformed sequences when converting pathnames.

Validate a pathname before using it in a filesystem operation.
Choose informational output before validating supplied pathnames;
an invalid pathname must not defeat a recognised informational
option's precedence.  An invalid positional pathname is an entry
error with status `42`.  Without `-k` or `--keep-going`, stop the
invocation; with either option, skip that entry, remember the first
error, and continue with the remaining entries.  Do not resolve,
inspect, or rename an entry whose supplied pathname is invalid.

An invalid list-file pathname is fatal with status `42` even with
`-k` or `--keep-going`: do not attempt to open it or process entries.
The first-error rule still determines the final exit status.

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

Resolve each pathname's directory part using the platform adapter,
then append the original basename.  POSIX platforms use `realpath(3)`;
native Windows uses parent-directory handles and native Windows
pathname interpretation as specified under Platform adapters.
This resolves the directory part and intermediate directory links
while preserving a final symbolic-link basename as the rename target.
Consequently, paths through an intermediate directory symlink that
resolve to the same absolute pathname are deduplicated.  Retain
case-sensitive comparison regardless of filesystem behaviour.

Resolution is performed in input order before sorting.  If
the platform adapter cannot resolve the directory part, the entry fails
with the cause-based status specified under Processing errors and
exit statuses.  Without `-k` or `--keep-going`, that first
failure stops the invocation and no file is renamed.  With either
option, later entries are still resolved; only successful
resolutions are then sorted, deduplicated, and processed.  Paths
that failed to resolve are not deduplicated against each other.

Deduplication is pathname-based, not based on filesystem object
identity.  Different absolute pathnames are not merged merely because
they refer to the same file, including hard links.  Do not dereference
the final symbolic link during file selection.  The `-f` list source is
an exception: open it with `fopen(3)` or its wide-character native
Windows adapter, following a symbolic link supplied as the list-file
argument.  Renaming a symbolic link operates on the supplied pathname
and never on its target.

### Eligible files

Regular files and symbolic links are eligible for renaming.  When a
symbolic link is renamed, operate on the link itself and retain its link
target unchanged.  For example, a link named
`3. link.txt` pointing to `../5. realfile.txt` is renamed to
`3 link.txt`, while its target remains `../5. realfile.txt`.
A broken symbolic link remains a symbolic link and is eligible for
renaming; operate on the link itself.

Classification of an input uses metadata of the supplied directory
entry without following a final symbolic link.  If that metadata
cannot be read, the entry is an error.  Without `-k` or
`--keep-going`, the first such failure ends the invocation.  With
either option, remaining entries are still processed and the first
error is remembered.  A missing file remains status `2`.
Permission denied is status `13`; an actual I/O failure is status `5`.
Other source-metadata failures use the cause-based status table below,
with status `1` for an unmapped cause.

Irrelevant files are successfully skipped with one warning for each
file.  Irrelevant files include special files, including device files,
files marked hidden as specified below, files already in canonical
form, and files with no matching number prefix.  Directories
are not renamed as files.
A name that refers to a directory rather than a regular file fails
with status `21`: a positional argument, a filename-list entry, or
the list file given to `-f` that is itself a directory.

After source inspection succeeds, reject directories before selecting
skip warnings.  Skip unsupported file types before checking hiddenness.
For eligible types, check hiddenness before number matching.  A failed
match selects the unmatched warning; a successful match whose output
is unchanged selects the canonical-form warning.  Emit one warning for
each skipped entry, using the diagnostic catalogue below.

A basename that begins with `.` is not hidden for that reason.
Hiddenness is determined only from filesystem attributes or flags
on the supplied directory entry.  Do not follow a final symbolic
link when reading those attributes.  POSIX permission bits do not
mark a file hidden.

On native Windows and Cygwin, a file is hidden when
`FILE_ATTRIBUTE_HIDDEN` is set on that directory entry.  This also
applies to native Windows executables built using MSYS2.  On macOS
and FreeBSD, a file is hidden when `UF_HIDDEN` is set on that entry.
NetBSD, OpenBSD, and Linux have no corresponding hidden attribute
under this policy; files on those systems are not skipped as hidden.

An otherwise eligible, non-hidden name beginning with `.` has no
matching number prefix,
because the dot precedes any numeric part, so it is skipped with a
warning as unmatched.

### Rename collisions and partial completion

If the canonical destination exists as a symbolic link, `rename(3)`
replaces that directory entry with the source.  The destination link is
thereby removed; its target is neither renamed nor modified.  Do not
remove the link target.

Destination-symbolic-link replacement must use a single rename
operation, including on native Windows.  Do not delete or unlink the
destination link separately before attempting the rename.  If the
operating system or filesystem rejects replacement, use the
cause-based rename-error rule; do not use a delete-then-rename
fallback.  This policy does not establish that every required link
replacement is available on every intended target.  Native platform
verification remains required, including Windows directory-symlink
destinations and broken links.

If the canonical destination exists as a regular file, do not overwrite
it.  The rename fails with status `17`.  Errors from `rename(3)` use
the cause-based status table below, with `1` for an unmapped cause.
A file already in canonical form is still handled as a skip under the
rule above, not as a destination collision.

If the canonical destination exists as neither a regular file nor a
symbolic link, do not overwrite it; fail with status `1` without calling
`rename(3)`.
If destination inspection fails, do not overwrite it or call
`rename(3)`.  Use the cause-based status table below, with status `1`
for an unmapped cause.
A missing destination is permitted and is not an inspection failure.

If two distinct inputs produce the same destination pathname, the
result depends on the type left by the first successful rename.  A
regular file prevents the second rename with status `17`; a symbolic
link is replaced by the second rename under the rule above.

Successful renames remain in place if a later operation fails.
No rollback is performed during an invocation.  This applies both
with and without `--keep-going`.

### Successful and verbose output

A completed rename prints nothing by default.  With `-v` or
`--verbose`, print one line to standard output for each completed
rename:

    renamed: "old" -> "new"

With `-n` or `--dry-run`, print one line to standard output for each
proposed rename in the same form, replacing `renamed` with `rename`:

    rename: "old" -> "new"

No file is renamed, created, overwritten or deleted in dry-run mode.
Skipped files do not produce this line.  Here, `old` is the pathname as supplied by the user.  After
deduplication, that is the first-seen spelling of the surviving
entry.  The `new` pathname retains that directory spelling and
replaces only the final filename with its canonical form.
Neither field uses the resolved absolute pathname.  Files that
are skipped, including files already in canonical form, do not
produce this verbose line.  Their required warning behaviour is
unchanged.  No other successful-operation output is produced.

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
and file operations.  Render the supplied spelling with the quoting
and escaping rules below, rather than emitting unsafe bytes literally.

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

Use fixed English diagnostic templates and fixed British-English
cause descriptions, not locale-dependent operating-system messages.
Quote the affected pathname or option with the representation below.
For a malformed filename-list record, identify the list source and
its one-based line number.  Count ignored comment and blank lines;
CRLF is one terminator, and a BOM does not add a line.  Identify
standard input explicitly rather than presenting it as a file named
`-`.

For an unmapped native failure, include the original numeric error
code and its symbolic name when available.  Identify whether the
number is an `errno` or a native Windows error code.  These native
diagnostic codes may differ between platforms; the documented
leadnum exit-status assignments do not.  Do not describe every
status-`1` failure as operation not permitted.

Examples of the approved diagnostic structure are:

    leadnum: ERROR: Cannot open filename list "names.txt": Permission denied.
    leadnum: ERROR: Filename list "names.txt", line 3: Invalid UTF-8.
    leadnum: WARN: Skipping "3 notes.txt": Already in canonical form.

Use the exact templates, cause descriptions, and diagnostic-selection
rules in the [diagnostic catalogue](docs/diagnostics.md).
That catalogue is incorporated into this specification.
Do not append help hints, summaries, native message text, or extra
punctuation to its templates.

### Output failures

Check every output write and explicit flush.  Write and flush each
error diagnostic, warning, and verbose rename line before continuing
to the next operation.  Check writes of help, version, and licensing
output and explicitly flush that output before returning success.
Every statement that informational output returns status `0` assumes
that its writes and final flush succeed.  Informational precedence
suppresses command-line errors, not output failures.

An output-write or output-flush failure is fatal, even with `-k` or
`--keep-going`.  Stop further processing when the failure is detected;
do not roll back completed renames.  Record its cause using the same
fixed cause-based exit statuses as other errors.  Preserve any earlier
recorded error as the final status.  A successfully emitted warning
does not count as an earlier error.

If a write to standard output fails, attempt the catalogue's
standard-output write-error diagnostic once on standard error.  If
an explicit flush of standard output fails, attempt its flush-error
diagnostic once instead.  Check and flush that diagnostic as well.
If a write to or flush of standard error fails, stop without attempting
another diagnostic.  Do not recurse, retry diagnostics, or redirect
them to standard output.  The first-error rule still applies when
reporting an output failure itself encounters another failure.

On POSIX targets, including Cygwin, ignore `SIGPIPE` so that a broken
pipe is handled through the normal output-error path rather than
signal termination.  Translate native Windows broken-pipe failures
to the same cause-based status.  Use status `28` for no space left
on device (`ENOSPC`) and `32` for a broken pipe (`EPIPE`).  Other
causes retain their documented assignments or the status-`1` fallback.

### Quoting and escaping user input

Use one representation for pathnames and other quoted user input in
errors, warnings, and verbose rename output.  Enclose each field in
ASCII double quotes.  Preserve ordinary Unicode text as UTF-8, with
the following escapes taking precedence over literal output:

* Encode an ASCII double quote as `\"` and a backslash as `\\`.
* Encode tab, carriage return, and line feed as `\t`, `\r`, and `\n`.
* Encode other ASCII control characters (U+0000 through U+001F) and
  DEL (U+007F) as `\xHH`, using exactly two uppercase hexadecimal
  digits.  The named escapes above take precedence for tab, carriage
  return, and line feed.
* Encode non-ASCII Unicode control and format characters, and line
  and paragraph separators, as `\u{HEX}`.  These are General Category
  `Cc`, `Cf`, `Zl`, and `Zp`; `HEX` is the Unicode scalar value in
  uppercase hexadecimal.
* Encode each invalid UTF-8 byte individually as `\xHH`, using
  exactly two uppercase hexadecimal digits.
* Encode an unpaired UTF-16 surrogate as `\uHHHH`, using exactly
  four uppercase hexadecimal digits for the original code unit.

Do not emit user-supplied terminal-control characters literally.
Every error or warning occupies one physical output line, terminated
by one line feed.  Each verbose rename also occupies one physical
line.  The double quotes already shown in the verbose format are
the field delimiters; do not add another pair around each pathname.

For example, a pathname containing a line feed is displayed as
`"notes\nnext.txt"`, while a literal backslash followed by `n` is
displayed as `"notes\\nnext.txt"`.  A double quote in a pathname is
displayed as `"notes\"next.txt"`.

Escaping changes only the output representation.  It does not alter
pathnames passed to filesystem operations or make invalid encodings
acceptable.  Do not replace invalid bytes or unpaired surrogates
with a replacement character in diagnostics.  The quoted form is not
shell quoting and must not be described as directly reusable shell
input.

### Processing errors and exit statuses

Use fixed, project-defined exit-status numbers on every supported
platform.  Base error assignments on POSIX `errno` meanings and the
underlying failure causes, not merely the operation that failed.
Translate native error causes to the documented leadnum statuses;
do not return host `errno` or Windows error numbers directly.
POSIX error names do not imply portable numeric values.

Apply the cause-based assignments below to list-file access, path
resolution, source and destination metadata inspection, rename
operations, and output writes and flushes.  Match the native cause,
including Windows equivalents, to the documented error meaning.
Status `2` applies only to a
required file or directory that does not exist (`ENOENT`), not to
resolution failures generally.  Do not classify every open, read, or
inspection failure as an I/O failure.  For a cause without an explicit
assignment, use status `1` as a generic fallback and identify the
actual cause in the diagnostic; do not mislabel it as `EPERM`.
A missing final destination remains normal, not an error.

The specified error assignments and success statuses are listed below.
The final exit status follows the first-error rule below, even if a
later fatal error has a different assignment.

* `0`: all specified files were handled successfully.
* `1`: operation not permitted (`EPERM`), an unmapped failure cause,
  or an existing destination that is neither a regular file nor a
  symbolic link.
* `2`: a required file or directory does not exist (`ENOENT`).
* `5`: an actual I/O failure (`EIO`).
* `7`: the entry list exceeds the 1024-entry limit (`E2BIG`).
* `12`: memory allocation fails (`ENOMEM`).
* `13`: permission denied (`EACCES`).
* `17`: the canonical destination already exists as a regular file
  (`EEXIST`).
* `20`: a directory component is not a directory (`ENOTDIR`).
* `21`: a specified name (a positional argument, a filename-list
  entry, or the `-f` list file) names a directory rather than a
  regular file.
* `22`: positional arguments and `-f` are combined in one invocation,
  `-f` is given more than once, arguments are supplied without any
  input selection, or a filename-list line contains a NUL byte
  (`EINVAL`).
* `28`: no space left on device (`ENOSPC`).
* `30`: an operation requires writing to a read-only filesystem
  (`EROFS`).
* `32`: a broken pipe (`EPIPE`).
* `38`: a pathname or component exceeds a platform limit, or a
  filename-list line exceeds 4096 bytes excluding its terminator
  (`ENAMETOOLONG`).
* `42`: a supplied pathname or filename-list line has invalid
  encoding, including an encoding failure during conversion for the
  platform's rename API (`EILSEQ`).
* `255`: an invalid option or invalid parameter for a valid option was
  supplied.

A specified name that names a directory rather than a regular file
fails with status `21`.  This covers positional arguments,
filename-list entries, and a list file given to `-f` that is itself
a directory.  Invalid supplied pathname encoding and encoding failures
during pathname conversion have status `42`.  Other conversion failures
use their underlying cause, including allocation failure, rather than
being treated as malformed encoding.
Apply the validation and continuation rules under Pathname encoding.

Before calling `rename(3)`, identify the existing canonical destination
without dereferencing its final symbolic-link component.  An existing
regular-file destination fails with status `17`.  An existing symbolic
link may be replaced by `rename(3)`.  Any other existing destination
type fails with status `1` without being overwritten.  If destination
inspection fails, do not call `rename(3)`; use the cause-based table
above.  Errors from `rename(3)`, including rejected single-operation
destination-symbolic-link replacement, use the same table.  Unmapped
causes have status `1`.  Do not delete the destination link and retry
the rename.

There is no extra lock or retry if another process changes a source
or destination between inspection and rename.  Re-check the
destination type immediately before `rename(3)`, then call it.
The statuses above apply to what is observed at those times.  No
rollback is performed.

A required file or directory that does not exist fails with status
`2`.  Other path-resolution failures use their cause-based assignments
above, or status `1` for an unmapped cause.
These resolution failures are detected in input order before sorting.
Without `-k` or `--keep-going`, the first such failure stops the
invocation with no renames.  With either option, resolution continues
for the remaining entries, then only successfully resolved entries
are sorted,
deduplicated, and processed.  A resolution failure does not replace
an earlier recorded error from filename-list input.

Without `-k` or `--keep-going`, normal file processing terminates at the
first error and returns that error's status.  With either option,
processing continues after entry-specific, non-fatal errors so that
the remaining files are attempted.  The final exit status is the code
of the first error encountered, even when later errors have different
codes or are fatal.  Warnings for successfully skipped irrelevant
files do not affect the exit status.

The entry-list limit (status `7`), invalid list-file pathname encoding,
list-file open or read failures, output-write or output-flush failures,
and allocation failures anywhere in the program are fatal.  Report
the fatal error when standard error is usable and stop further work
even with `-k` or `--keep-going`.  Allocation failure has status `12`
when no earlier error was recorded; otherwise return that earlier
error's status.
The same first-error rule applies to other fatal failures.
The entry-list limit and list-file input failures occur before any
rename.  Allocation failure may occur later; earlier successful
renames are never rolled back.

### Informational options

The following options print information and exit with status `0`
when the output is successfully written and flushed:

* `-h`, `-H`, `--help`: help text.
* `-V`, `--version`: version information.
* `-L`, `--licence`, `--license`: licensing text.

Base the help text on the `SYNOPSIS` section of the
[leadnum(1) manual page](man/man1/leadnum.1), and keep its
invocation forms in sync with that section.  Print the same help
text for all three aliases and when invoked without arguments.

Print this exact text to standard output, with one line feed after
each line, including the last, and no additional text:

    Usage:
    leadnum [-k] [-n] [-v] [--] file ...
    leadnum [-k] [-n] [-v] -f list
    leadnum [-h] [-H] [-L] [-V]

For `-V` and `--version`, print `leadnum ` followed by the embedded
version and one line feed to standard output, with no additional text.
The current output is:

    leadnum 0.1.0

Precedence is help, then version, then licence, then normal file
processing.  Help ignores all other command-line parameters.
Version takes precedence over licence and normal processing; licence
takes precedence over normal processing.

Recognise informational options only within the option prefix, using
the same `getopt(3)` boundaries as processing options.  Recognise
short options in clusters within that prefix.  Neither long options
nor clustered short options after the first positional filename or
the end-of-options marker request informational output.  An argument
consumed as an option value does not request informational output.

Inspect the entire option prefix before choosing informational
output; do not exit immediately on the first informational or invalid
option as the referenced `plm` script does.  Defer command-line errors
until this inspection is complete.  If an informational request is
selected, print only the selected information and exit with status
`0` without reporting the deferred errors or doing file processing.
Do not open a filename list, resolve paths, or build the entry list
before making this decision.  Do not inspect positional arguments
for further informational requests.

For example:

    leadnum --help file.txt
    leadnum -vh file.txt

Both print help without processing files.  In contrast:

    leadnum file.txt --help
    leadnum file.txt -vh

Both select two positional filenames; neither requests help.
An explicit `--` before either informational-looking token has the
same protective effect.  An option value also does not request help:

    leadnum -f --help

This selects a list file named `--help`.  A `-f` token after the first
positional filename is itself a filename, not a list-file option.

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

After informational-option precedence is applied, report only the
first command-line syntax error in option-scanning order and stop
with status `255`.  Do not also report selection-mode conflicts.
If syntax is valid, reject a repeated list-file option first, then
mixed selection modes, then absence of any input selection.  Report
one diagnostic and stop with status `22`.  Invocations such as
`leadnum -v` or `leadnum --` without any input selection are errors;
invocation without arguments still prints help and returns `0`.
An empty list selected with `-f` retains its specified behaviour.

The manual page must include this example for processing regular files
below a directory with `find(1)`:

    find directory -type f -print | leadnum -f -

That pipeline uses newline-terminated names.  Pathnames that contain
CR, LF, or NUL cannot be represented.  A `find(1)` line that is empty,
whitespace-only, or whose first character is `#` is ignored as a
list line, not passed as a filename.  Lines longer than 4096 bytes
excluding the terminator, and ill-formed UTF-8, are list errors.
The 1024-entry limit still applies.

## Licensing

The program is provided under the 2-Clause BSD license in
[LICENSE.txt](LICENSE.txt).  The supplied copyright notice is
Copyright (c) 2026 Upperstream.  Retain the supplied plain-text licence
as the authoritative licensing text.

## Open decisions

These questions are not additional requirements.  Resolve them with
the project owner before implementing the affected behaviour.

### Packaging and support

* Verify minimum-runtime compatibility and single-operation
  destination-symbolic-link replacement on the intended platforms.
* Choose the release-signing policy and publishing automation.
* Select and review the complete `DISTFILES` listing
  under the settled source-archive and reproducibility contract.
* Verify the actual macOS dependency lists against the settled
  dynamic system-library and static non-system-library policy.
* Verify that Cygwin builds have no dynamic dependencies other than
  `cygwin1.dll` and Windows system DLLs, and that native Windows and
  MSYS2-hosted native builds have no dynamic dependencies other than
  Windows system DLLs, including the built-in UCRT.
* Define the policy for numbering future versions.  The current
  version and version-output contents are settled above.

### Testing

* Decide how the POSIX shell integration tests cover fixtures that
  POSIX utilities cannot create or inspect.  These include hidden
  flags and attributes on FreeBSD, macOS, Cygwin, and native Windows,
  native Windows symbolic links created under MSYS2, and native
  Windows arguments containing malformed UTF-16.

