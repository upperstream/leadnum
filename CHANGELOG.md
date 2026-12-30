# Changelog

## [v0.1.0][]

### Added

* Add `make install` with `PREFIX`, `BINDIR`, `DATADIR`, `MANDIR`,
  `DOCDIR`, and `DESTDIR` defaults, missing and out-of-date checks,
  stripped installed binaries, flat user documentation, and
  manual-page database updates via `tools/mandbwrapper.sh`.

* Add a feature-request ticket for `make install`, covering installation
  directories, stripped binaries, user documentation, manual-page
  database updates and unresolved packaging decisions.
* Add a feature-request ticket for `-n` and `--dry-run` previews of
  positional and list-file renames, using the verbose output format
  with `rename:` instead of `renamed:`.
* Add `-v` and `--verbose` output for positional files, printing each
  completed rename with escaped pathnames and stopping on output
  failures without rolling back completed renames.
* Extend rename integration coverage for verbose flags, pathname
  spellings, deduplication, ordering, escaping, and output failures.
* Add GitHub Actions workflow to build and test on push events, running
  on Ubuntu and macOS with Apple Silicon runners.
* Rename positional filenames on POSIX platforms: match leading numbers
  as specified in `docs/syntax.md`, resolve and deduplicate entries by
  absolute pathname, skip irrelevant files with warnings, protect
  existing destinations, and stop at the first error.  The `-k` and
  `-v` options are accepted without effect for now.
* Validate the command line, reporting invalid options and parameters
  with status `255` and selection conflicts with status `22`.
* Quote and escape pathnames in diagnostics, and keep number matching,
  escaping, and POSIX filesystem calls in separate source files.
* Add a rename integration suite and run it with `make test`.
* Add `-V` and `--version` output using a generated C header and the
  authoritative `VERSION` file, fixed at `0.0.1` until requested
  otherwise.
* Add version integration checks for exact output, informational-option
  precedence, and option-prefix boundaries.
* Add synopsis-based usage output with a `Usage:` header for `-h`,
  `-H`, `--help`, and invocation without arguments.
* Add focused help and licensing acceptance checks while retaining the
  full CLI expectations, and run both integration suites with make.
* Add `tools/issue.sh close` to close tickets by ID or pathname, move
  them to `issues/closed/`, and remove their open-list entries,
  retaining the original open ticket if the list update fails.
* Wrap ticket moves in `vcs_move`, using `git mv` to stage the rename
  while leaving ticket metadata edits unstaged and retaining rollback.
* Add `CONTRIBUTING.md` explaining repository-local issue tickets,
  creation, updates and manual closure instead of GitHub Issues.
* Add `tools/issue.sh` to create open tickets and append their links to
  `ISSUES.md`, with prompted input or an editor, editable ticket IDs and
  short subjects, collision handling, and integration tests.
* Add multi-agent development and modification workflow instructions to
  AGENTS.md, defining subagent delegation for integration test updates,
  review, implementation, and feedback loops.
* Add an initial executable that prints the complete licence to standard
  output, ignores all arguments, and returns status `0`.
* Generate the embedded licensing source from `LICENSE.txt` with an awk
  script, preserving the authoritative text.
* Add a POSIX Makefile with `help`, `build`, `clean`, `test`, and
  `test-integration` (`it`) targets.  Unit tests remain planned.
* Add 50 POSIX shell integration cases for `-L`, `--license`, and
  `--licence`, covering exact licensing output, option parsing,
  diagnostics, and unchanged fixture files.
* Document licensing test invocation and coverage, including failures
  for full CLI behaviour not yet implemented by the initial executable.
* Define VCS commit-message standards covering Conventional Commits
  types, imperative wording, a 50-character subject limit, body
  formatting, and separate attribution trailers.
* Link contributor guidance, document standards, commit-message
  standards, and attribution rules from the README.

### Changed

* Bump the version to `0.1.0`, updating `VERSION` and the generated
  `src/version.h`, and record the new version in `SPEC.md` and
  `TODO.md`.

* Move the developer specification from `docs/` to the project root,
  update references and source-archive requirements, and distinguish it
  from user documentation.  Remove its referral from the manual page.
* Drop the licensing-only checks that expected silence for invocations
  without informational options, which now process files or report
  errors.
* Require `snake_case` for C identifiers and upper-case `SNAKE_CASE`
  for macros, and rename existing non-conforming identifiers while
  preserving externally specified names.
* Require a separate declaration for each initialised variable and split
  existing grouped declarations with initialisers.  Variables without
  initialisers may still share a declaration.
* Print licensing text only for recognised `-L`, `--license`, or
  `--licence` options, with help taking precedence.  Other invocations
  do nothing and return status `0` until file processing is implemented.
* Keep the manual page focused on target behaviour and requirements,
  with implementation status in the README and test results in reports.
* Specify the manual's `SYNOPSIS` as the basis for help output from
  `-h`, `-H`, `--help`, and invocation without arguments.
* Require Git when opening tickets and stage the new ticket and updated
  `ISSUES.md`.  Closing also stages the updated list while preserving
  previously staged ticket contents and unrelated staged changes.
* Roll back ticket and list changes and restore the previous Git index
  if automatic staging fails, including partial staging and interrupted
  publication.  Isolate Git operations for future backend adaptation.
* Rename `tools/issue.sh add` to `tools/issue.sh open` without retaining
  the old verb as an alias, and update the instructions and tests.
* Permit Gemma-4 as an alternative to Gemini for final-stage document
  review of feature and documentation changes in AGENTS.md.
* Leave spelling and sentence spacing in ticket text, filename short
  subjects and subject metadata to contributors, noting that AI agents
  may apply the project conventions automatically.
* Extend the AGENTS.md workflow to require final-stage document review
  by Gemini 3.7 Flash or higher for feature and documentation changes.
* Refactor and streamline README.md to eliminate redundancies,
  consolidating processing rules, CLI options, and exit statuses into a
  concise user-facing guide.
* Update contributing guidance in README.md to specify AI agent
  contribution instructions referencing AGENTS.md and project skills.
* Apply documentation prose and spelling rules to commit-message
  subjects and bodies, with commit structure and attribution kept in
  their respective skills.

[v0.1.0]: https://github.com/upperstream/leadnum/releases/tag/v0.1.0
