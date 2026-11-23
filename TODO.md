# Development TODO

These items were identified during the design-readiness review.  Resolve
behavioural decisions with the project owner before implementing the
affected functionality.  Keep settled requirements in `docs/SPEC.md` and
`docs/syntax.md` authoritative when closing these items.

## Number matching and canonical output

* [x] Reconcile the grammar with the examples that must remain
  untouched.  An empty separator and an unrestricted remainder
  currently allow fallback parses for forms such as `3.-third`,
  `3  third`, `3３`, and `3〜5`.
* [x] State explicitly whether rejection rules override every otherwise
  valid fallback parse.
* [x] Define the canonical numeric form consistently.  The introductory
  definition permits only ASCII digits, while the output rules retain
  decimal full stops and range hyphens.
* [x] Decide whether the listed single-character Unicode forms are an
  exhaustive set.  The syntax document currently calls the list both
  non-exhaustive and authoritative.
* [x] Define an ordinal postfix precisely, including accepted suffixes,
  case, and the boundary after the suffix.
* [x] Define the numeric representation and its maximum value, or
  canonicalise digit runs as strings and reconsider exit status `34`.
* [x] Add unambiguous examples for separators followed by punctuation,
  whitespace, digits, and number-like remainder text.

## Paths, entries, and filesystem behaviour

* [x] Define which supplied spelling survives when differently written
  paths resolve to the same absolute pathname.
* [x] Define how path-resolution failures participate in sorting,
  deduplication, `--keep-going`, and first-error selection.
* [x] Define the result for an empty filename list.
* [x] Define the treatment of invalid UTF-8, embedded NUL bytes, and
  overlong input lines in filename lists.
* [x] Define exactly which characters count as whitespace when deciding
  whether a filename-list line is whitespace-only.
* [x] Define hidden-file detection for each platform.  State whether the
  attributes of a symbolic link or its target are inspected.
  Inspect the entry itself: `UF_HIDDEN` on FreeBSD and macOS, and
  `FILE_ATTRIBUTE_HIDDEN` on native Windows and Cygwin.  NetBSD,
  OpenBSD, and Linux have no hidden-attribute skip.  A leading dot
  does not itself make a file hidden.
* [x] Define behaviour for broken symbolic links and metadata failures
  encountered while classifying an input or destination.
* [x] Define the expected behaviour when another process changes a
  source or destination between inspection and rename.
* [x] Document the filename limitations of the `find(1)` pipeline
  example, including line terminators and ignored comment or
  whitespace-only lines.

## Portability and supported platforms

* [x] Define the exact operating-system, architecture, compiler, and C
  runtime combinations that constitute the initial support matrix.
  The authoritative matrix is in `docs/SPEC.md`.  Windows requires
  version 1809 or later of Windows 10.  Use BSD base compilers and
  C17-capable versions of the named toolchains elsewhere; record
  exact compiler, SDK, and runtime-library versions with each verified
  build rather than freezing untested package versions.  The matrix
  defines intended coverage, not verified compatibility.
* [x] Define the portability layer for `getopt(3)`, `realpath(3)`,
  file-type inspection, symbolic links, and rename operations on native
  Windows.
  Use thin adapters around shared C17 logic, MinGW-w64 `getopt`,
  UTF-16 arguments and filesystem APIs, parent-directory handles,
  non-following entry metadata, and a single-operation rename
  backend.  Native Windows pathname interpretation is authoritative;
  do not emulate POSIX resolution.  API-variant and replacement-case
  verification remains covered by the unchecked item below.
* [x] Define the native Windows build environment in which POSIX make is
  expected to run.
  Use MSYS2 shell, make, and build utilities with UCRT64, CLANG64,
  and CLANGARM64 native toolchains as specified in `docs/SPEC.md`.
  MSYS2 is not a separate runtime target; the native executable must
  not require `msys-2.0.dll`.
* [ ] Verify that destination-symbolic-link replacement can be
  implemented with the required semantics on every supported platform.
  The policy is settled: use one rename operation, including on
  native Windows.  Never delete the destination link separately.
  Rejected replacement follows the cause-based rename-error statuses;
  no delete-then-rename fallback is permitted.  Native tests, including
  directory-symlink destinations and broken links, remain required
  before closing this item.
* [x] Establish the feasible extent of static linking on macOS and
  document any required dynamic dependencies.
  Dynamically link Apple system libraries, normally `libSystem` and
  its system dependencies; statically link all non-system libraries.
  Fully static executables are not a supported macOS build goal.
  Actual dependency-list verification remains pending.
* [ ] Verify permitted dynamic dependencies for Cygwin, native Windows,
  and MSYS2 builds.
  The policy is settled: Windows system DLLs, including the built-in
  UCRT, are permitted; Cygwin may additionally use `cygwin1.dll`.
  Other dependencies, including compiler support libraries, must be
  static.  Inspect actual direct and transitive dependencies for
  every architecture and toolchain variant before closing this item.

## Command-line interface and errors

* [x] Define whether `--file=value`, attached `-ffile`, and clustered
  short options are accepted.
  Short-option clusters and attached `-f` values follow `getopt(3)`.
  All options, including mapped long options and informational
  requests, are restricted to the option prefix.  Long options taking
  values require `=` within one argument; split at the first `=`.
  A bare `--file` is an invalid parameter, not a request to consume
  the next argument.
* [x] Define exact long-option name matching and the treatment of
  empty values and values supplied to argumentless options.
  Require exact names without abbreviations.  Reject `--file=` and
  any `=` suffix on argumentless options, including `--help=yes`
  and `--help=`.  Invalid forms do not request informational output;
  report status `255` unless a valid informational option in the
  option prefix takes precedence.
* [x] Reconcile the referenced `plm` scanning approach with the required
  global precedence of help, version, and licensing options over invalid
  options and parameters.
  Inspect the entire option prefix and defer errors before selecting
  help, version, or licensing output; do not exit early as `plm` does.
  Stop all option recognition at the first positional argument or an
  unconsumed `--`.  Long options obey their mapped short-option rules.
  Positional filenames and consumed option values never request
  informational output.
* [x] Define the status and continuation behaviour for list-file open
  and read failures, path-resolution failures, metadata failures,
  invalid input encoding, and allocations outside the entry list.
  Use fixed, platform-independent leadnum status numbers based on
  POSIX `errno` meanings and underlying failure causes.  Do not return
  native error numbers directly.  Use `7` (`E2BIG`) for the entry-list
  limit, `12` (`ENOMEM`) for allocation failure, and `17` (`EEXIST`)
  for a regular-file destination collision.  Use `5` (`EIO`) for
  actual I/O failures and `13` (`EACCES`) for permission denied across
  list-file access, path resolution, metadata inspection, and rename.
  These override generic operation-based statuses.  Malformed list
  lines use `42` (`EILSEQ`) for invalid UTF-8, `22` (`EINVAL`) for
  an embedded NUL byte, and `38` (`ENAMETOOLONG`) for exceeding
  4096 bytes excluding the terminator.  Keep the settled line-skipping
  and first-error rules.  List-file open or read failures, including
  standard input, are fatal even with `-k`; do not rename entries
  collected from a partially read list.  Allocation failure anywhere
  is fatal even with `-k`, without rolling back earlier renames.
  A later fatal error is reported but does not replace the first
  recorded error's final status.  Require UTF-8 for supplied POSIX
  pathnames and valid UTF-16 for native Windows filename arguments;
  reject malformed sequences, including unpaired surrogates, with
  status `42`.  Validate before filesystem access, after choosing
  informational output.  An invalid positional entry is skippable
  with `-k`; an invalid list-file pathname is fatal.  Apply `1`
  (`EPERM`), `2` (`ENOENT`), `20` (`ENOTDIR`), `30` (`EROFS`), and
  `38` (`ENAMETOOLONG`) wherever those causes occur.  Unmapped causes
  use `1` with the actual cause identified in the diagnostic.  A
  missing final destination is not an error.  The authoritative
  status table and continuation rules are in `docs/SPEC.md`.
* [x] Define the exact diagnostic text for every warning and error.
  Use fixed English templates and British-English cause descriptions,
  with quoted user input.  Malformed list records identify their
  source and one-based line number; name standard input explicitly.
  Unmapped native errors include the original numeric code and the
  symbolic name when available.  The input, processing, and skip
  catalogue and diagnostic-selection rules are settled in
  `docs/diagnostics.md`, incorporated into `docs/SPEC.md`.
  This includes first-syntax-error reporting, status `22` for arguments
  without an input selection, validation-check precedence, and one
  skip warning per entry.  Output writes and flushes are checked;
  flush each diagnostic and verbose rename line before continuing.
  Output failures are fatal even with `-k`, preserve the first error,
  and never roll back renames.  Attempt one standard-error diagnostic
  for a standard-output failure; stop without further diagnostics if
  standard error fails.  Ignore POSIX `SIGPIPE` and handle broken
  pipes as output errors.  Use `28` (`ENOSPC`) and `32` (`EPIPE`)
  for the corresponding causes.  Informational output succeeds only
  after successful writes and flush.
* [x] Define how quotes, control characters, invalid filename bytes, and
  other ambiguous pathname content are escaped in output.
  Use the quoted representation in `docs/SPEC.md` for diagnostics and
  verbose output.  Preserve ordinary UTF-8 text; escape quotes,
  backslashes, controls, format characters, line separators, invalid
  bytes, and unpaired surrogates.  Each diagnostic occupies one line.
* [ ] Define the help text, version numbering, and version-output
  contents.
  The help text for `-h`, `-H`, and `--help` is based on the
  `SYNOPSIS` section of `man/man1/leadnum.1`, as specified in
  `docs/SPEC.md`, which defines its exact wording and layout.
  Version output is `leadnum ` followed by the embedded version and
  one line feed.  Keep the current version at `0.0.1` until explicitly
  requested otherwise.  Future version numbering remains open.

## Build, installation, and distribution

* [x] Define the build, test, installation, and manual-formatting
  commands.
  Use `make` for help and the `build`, `test-unit`,
  `test-integration`, `test`, `man`, `install`, `clean`, and `dist`
  targets as specified in `docs/SPEC.md`.
  Build, test, and installation are offline.  Support command-line
  compiler and flag overrides without silently removing required C17
  or platform-linking settings.  Mandoc is required for manual
  regeneration and release preparation, not ordinary builds, tests,
  or installation from source releases.  These are interface
  requirements; implementation and verification remain open.
* [x] Define the installation prefix and all predefined installation
  locations.
  Use `PREFIX=/usr/local` with overridable `BINDIR`, `DATADIR`,
  `MANDIR`, and `DOCDIR` defaults as specified in `docs/SPEC.md`.
  Install the executable, manual source, formatted manual, README,
  and licensing text.  Support an empty-by-default `DESTDIR` for
  staging only.  Create directories and use modes `755` and `644`
  where supported; do not elevate privileges automatically.  Windows
  installation paths use the build shell's interpretation, not a
  hard-coded Program Files location.  The `install` target does not
  depend on `build`; it never compiles, links, or runs tests, and
  fails if the executable is missing or out of date.  Implementation
  and installation verification remain open.
* [ ] Define the source-tarball filename, exact contents, and
  reproducibility requirements.
  Use `leadnum-<version>.tar.gz` with one matching top-level directory
  and an explicit, version-controlled manifest.  The inclusion and
  exclusion rules are settled in `docs/SPEC.md`, including generated
  source needed for offline builds.  Normalise ordering and metadata,
  suppress variable gzip headers, and include the release timestamp.
  Require byte-identical archives for identical release inputs and
  documented tool versions.  Verify the manifest, repeated archive
  checksums, and a fresh offline build, test, and staged installation.
  Use GNU tar and GNU gzip for archive production, recording their
  exact versions per release.  Neither is required for ordinary
  builds, tests, or installation from a source release.  Use a
  top-level `DISTFILES` file with explicit relative filenames, one per
  line, including itself.  Reject wildcards, recursive directory
  entries, duplicates, absolute paths, parent traversal, and missing
  files.  Archive only listed files and necessary parent directories.
  Include top-level `VERSION` and `RELEASE-EPOCH` plain-text files
  for the single-line version and integer Unix release timestamp.
  Do not substitute the current time when recreating a release.
  Supply the formatted manual as `man/leadnum.1.txt` and install it
  into `DOCDIR`.  The complete manifest listing remains to be
  selected once implementation and release files exist; archive
  generation and release verification remain unimplemented.
* [x] Define the release process for suggested prebuilt binaries.
  Build from the verified source tarball associated with an immutable
  release tag.  Retain the suggested BSD, Linux-musl, and macOS
  architecture variants; do not add Windows artifacts implicitly.
  Publish only verified variants and identify missing ones explicitly.
  Require target-system tests, dependency audits, and minimum-runtime
  testing before compatibility claims.  Package the executable,
  documentation, and build report using the binary-archive naming
  contract in `docs/SPEC.md`.  Publish `SHA256SUMS`, verify uploaded
  assets, and require a new release identifier for corrections.
  Release execution, signing policy, and publishing automation remain
  outstanding; the exact source manifest and Makefile remain open.
* [x] Decide how MinUnit is incorporated without introducing an
  undeclared build or distribution dependency.
  Vendor `minunit.h` at an exact upstream commit, recording its origin
  and preserving its embedded MIT license notice.  Include it in
  source releases as a test-only dependency.  Incorporating the pinned
  revision and verifying its timers and link requirements remain
  implementation work.
* [x] Decide how integration tests drive the built executable.
  Use POSIX shell scripts with POSIX utilities only, run through `sh`
  from the `test-integration` target.  Unit tests retain MinUnit.
* [x] Split the self-test into `test-unit` (alias `ut`) and
  `test-integration` (alias `it`) targets.  The `build` target depends
  on `test-unit`, `test-integration` depends on `build`, and `test`
  runs both.
* [ ] Decide how the integration tests cover fixtures that POSIX
  utilities cannot create or inspect, as listed in `docs/SPEC.md`.
* [ ] Complete the POSIX Makefile targets required by `docs/SPEC.md`.
  Include the approved `man` target.  Exercise the build and test
  targets and verify GNU make and BSD make compatibility before
  treating the command contract as implemented.

## Documentation and repository maintenance

* [x] Bring `docs/syntax.md` into compliance with the project
  documentation standards, including sentence spacing and restrained
  emphasis.
* [x] Correct `accpetable numeric form` in `man/man1/leadnum.1`.
* [ ] Update the repository-state statement in `AGENTS.md` after the
  untracked Makefile, `src/`, and `tools/` work is accepted or removed.
  The current statement now distinguishes the tracked project from
  experimental licensing-text generation.  Acceptance or removal of
  that untracked work remains pending.
* [x] Keep low-level implementation and build policy in `docs/SPEC.md`
  rather than duplicating it in the user-facing `README.md`.
* [x] Recheck relative links, line wrapping, manual-page formatting,
  and consistency among the README, specification, syntax document, and
  manual after the design decisions are recorded.
