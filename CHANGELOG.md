# Changelog

## Unreleased

### Added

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
