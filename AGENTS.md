# Agent instructions for leadnum

## Project documents

Read the relevant documents before proposing or making changes:

* [README.md](README.md) introduces the project for users.
* [leadnum(1)](man/man1/leadnum.1) defines the project's target
  behaviour and requirements, not its current implementation status.
* [SPEC.md](SPEC.md) is the draft program specification, including
  unresolved decisions.
* [syntax.md](docs/syntax.md) is authoritative for acceptable filenames
  to rename, number matching, and canonical output.
* [LICENSE.txt](LICENSE.txt) contains the authoritative 2-Clause BSD
  licensing text.  Preserve its plain-text format.

The specification is still a draft.  Do not silently choose behaviour
for its open decisions or resolve contradictory requirements in code.
Ask the project owner when a change depends on such a decision.

## Documentation audiences

Keep `README.md` focused on end users: availability, installation,
usage, system requirements, help, and licensing.  Describe planned
features honestly until they are implemented and verified.

Keep the manual page focused on the project's goal and requirements.
Do not add current implementation or verification status to it.  Put
availability information in the README and test results in reports.

Keep user reference documents in `docs/` and the developer specification
in the project-root `SPEC.md`.

Keep implementation constraints, build policies, linking requirements,
and unresolved design decisions in `SPEC.md`.  Keep contributor and
agent workflow guidance in this file.  Do not add maintainer planning
or historical-document bookkeeping to the user-facing README.

When verified build and installation commands become available, put
user instructions in the README and development procedures here.

## Project skills and documentation style

Read and follow the project's [document standards][document-standards]
before writing or editing documentation.  If the skill is unavailable
through the skill loader, read its `SKILL.md` file directly.

In particular:

* Use British spelling, subject to the exceptions in that skill.
* Use two spaces between sentences on the same line, subject to the
  exceptions in that skill.
* Begin every sentence with a capital letter.  Rephrase a sentence that
  would otherwise start with a lower-case proper noun or identifier.
* Wrap prose at 72 characters, subject to the skill's exceptions.
* Prefer readability as plain text over rendered appearance.
* Avoid unnecessary emphasis.  Use underscores for italicised titles.

Keep detailed documentation conventions in the skill rather than
expanding this summary into a separate, competing style guide.

## Before committing

Before making any commit, review the intended changes and update
relevant documentation so that it is in line with those changes.  Leave
unaffected documentation unchanged.

If the project has a changelog, update it automatically for every commit
to describe the changes, following its existing format and conventions.
If no changelog exists, do not create one unless explicitly instructed.

Verify that relevant documentation updates and the update to any
existing changelog are included in the commit, and that unrelated
changes are not.  Keep commit-message attribution separate.

## Implementation constraints

Use C17.  GNU make is primarily assumed, but the Makefile must also work
with BSD make and must use only POSIX make features.  Do not use GNU
make or BSD make extensions.  Do not introduce CMake, Autoconf, or
Automake.  Consult `SPEC.md` for platform, compiler,
static-linking, and deliverable requirements.

Use MSYS2 as the build environment for native Windows executables,
not as a separate runtime target.  Follow the toolchain and
architecture assignments in `SPEC.md`.  Native executables
must not depend on `msys-2.0.dll` or `cygwin1.dll`.

Program-generated messages must be in English regardless of the user or
system locale.  Use British spelling and two spaces between sentences.
Prefer `licensing` where applicable.  When a noun is needed,
`license` may use that spelling with any capitalisation.  Do not alter
user-supplied pathnames or other quoted user input to follow these
language rules.
The `license` exception applies only to that word; apply the normal
British-spelling rule to other words ending in `-ense` or `-ence`.

Require fully statically linked executables for FreeBSD, NetBSD,
OpenBSD, and Linux.  Native Windows builds may dynamically depend
only on Windows system DLLs, including the built-in UCRT.  Cygwin
builds may additionally depend on `cygwin1.dll`.  All other Windows
dependencies, including compiler support libraries, must be static.
On macOS, dynamically link Apple system libraries and statically
link all non-system dependencies.  Do not pursue fully static macOS
executables.  Verify actual dependency lists before claiming that
a build complies with these policies.
The minimum versions are FreeBSD 14.4, NetBSD 10.0, OpenBSD 6.4,
macOS Sonoma, and Windows 10 version 1809.  Target popular Linux
distributions with kernel 4.18 or later: RHEL 8 or later, Debian 11
or later, Ubuntu 22.04 or later, Arch Linux, and their descendants.
Support Debian and Arch Linux families with or without systemd; do
not introduce a systemd dependency.  Follow the architecture coverage
and compiler-version policy in `SPEC.md`; official Arch Linux
coverage is x86_64, with alternate-init support referring to
derivatives.  Consult the specification's open packaging decisions
before choosing platform runtime dependencies.

Read and follow the [suckless coding style][coding-style] when writing
or modifying source code and tests.  Apply the project-specific
language and portability precedence in
[SPEC.md](SPEC.md#coding-standard):
use C17 and do not assume POSIX facilities on every target.
Use lower-case `snake_case` for project-defined C identifiers and
upper-case `SNAKE_CASE` for macros, as specified there.  Preserve
externally specified names, including feature-test macros.
Rename existing identifiers that do not follow these rules.
Declare each initialised variable separately.  Variables without
initialisers may share a declaration.
Documentation remains subject to the document standards above.

For non-trivial design changes, present options and their trade-offs,
then obtain the project owner's explicit decision before implementing.
Keep changes focused and avoid unrelated stylistic rewrites.

## Feature development and modification workflow

Every time a feature is being implemented or modified:

1. Delegate a subagent to update the integration test case.
2. Delegate another subagent to review the integration test
   modification.
3. Delegate yet another subagent to implement or modify the feature.
4. Delegate yet another subagent to perform the integration test and
   give feedback to the implementer subagent.

Repeat implementation and testing until the test is successfully
completed.  If an error sticks consistently, abort the loop.

At the final stage of feature implementation or modification, delegate a
document review to Gemini 3.7 Flash or a higher model, or to Gemma-4,
in order to keep documentation concise and essential.

For document-only updates, the loop of implementation, modification,
and integration testing is not necessary, but document review by
Gemini 3.7 Flash or a higher model, or by Gemma-4, must still be
conducted at the final stage.

## Verification and reporting

The current executable implements help, version, and licensing
selection, command-line validation, and positional rename mode on
POSIX platforms, including `-v` and `--verbose` output for completed
renames.  The `-k` option is accepted without effect, and a valid `-f`
invocation does nothing and returns status `0`; their behaviour and
the native Windows adapter remain planned.
The current version is `0.0.1`; do not increment it without an explicit
request from the project owner.  Keep `VERSION` authoritative and
regenerate `src/version.h` rather than editing the header manually.

A GitHub Actions workflow automatically verifies builds and tests on
push events, running on Ubuntu and macOS runners.  All commits must
pass the automated workflow; do not commit changes that cause test
failures.

Use `make build` to build it and `make test` to run all integration
suites.  Run the incremental acceptance checks separately with
`sh tests/integration/help.sh ./leadnum --help-only`,
`sh tests/integration/version.sh ./leadnum --version-only`, and
`sh tests/integration/license.sh ./leadnum --licensing-only`.
Run `sh tests/integration/rename.sh ./leadnum` for positional rename
mode, including verbose output.  The suites do not yet cover `-k` or
`-f` list processing.  Unit tests and installation targets remain
planned.

Run the ticket tool tests with `sh tests/integration/issue.sh`.
Set `ISSUE_SHELL` to select another shell for the tool.  These tests
require a writable `TMPDIR` and use disposable ticket roots; never use
the repository's own tickets as test fixtures.

For documentation changes:

* Check relative links and documentation formatting.
* Keep user-facing examples consistent with the number syntax.
* Distinguish intended targets from tested platform support.
* Preserve the distinction between settled requirements and questions.

For future implementation changes, run the relevant available builds
and tests.  Exercise rename operations only on disposable test files,
not on the user's working files.  Report the commands run, their
results, and anything that could not be verified.

[document-standards]: .agents/skills/document-standards/SKILL.md
[coding-style]: https://suckless.org/coding_style/
