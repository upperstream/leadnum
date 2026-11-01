---
name: vcs-commit-message-standards
description: Write commit messages for any version-control system.
metadata:
  version: "1.0.0"
---

# Commit-message standards

Apply this skill when composing or reviewing commit messages for any
version-control system.  Load [document-standards][prose] for prose
formatting and [vcs-commit-message-attribution][attribution] for
attribution trailers.

## Sources and precedence

This standard combines [Conventional Commits 1.0.0][conventional] for
types and prefixes, the [basic message standard][basic] for structure
and imperative wording, and [document-standards][prose] for prose and
spelling.  Spelling rules in `document-standards` apply to the subject
description and body.  The 50-character subject limit takes precedence
over the 72-character wrapping rule.

## Subject

Use `<type>[optional scope][optional !]: <description>`.

* Keep the entire subject on one line of at most 50 characters.  Do not
  end it with a full stop.
* Use lower-case Conventional Commits types (such as `feat`, `fix`,
  `chore`, `docs`, `refactor`, `perf`, `test`, `build`, `ci`, `style`).
* An optional parenthesised scope identifies the affected component,
  for example `chore(deps): Bump version to 3.0.65`.
* Begin the description with a capitalised imperative verb from the
  basic standard's [terminology list][verbs]: `Add`, `Cut`, `Fix`,
  `Bump`, `Make`, `Start`, `Stop`, `Refactor`, `Reformat`, `Optimize`,
  or `Document`.  Examples: `docs: Document commit-message rules` or
  `perf(parser): Optimize image assembly`.
* Apply `document-standards` spelling to the description (use
  `Optimize` per its exception).  Preserve proper names and identifiers.
* Mark breaking changes with `!` before the colon, a `BREAKING CHANGE:`
  footer, or both.

## Body and footers

* A body is optional.  If present, separate it from the subject with a
  blank line, explain what changed and why, and wrap prose at 72
  columns.
* Put issue references and footers (such as `Refs: #123` or
  `BREAKING CHANGE: Description`) in a separate block preceded by a
  blank line.
* Keep attribution trailers in a separate block at the end, intact and
  unwrapped.

[basic]: https://gist.github.com/turbo/efb8d57c145e00dc38907f9526b60f17
[verbs]: https://gist.github.com/turbo/efb8d57c145e00dc38907f9526b60f17#subject-line-standard-terminology
[conventional]: https://www.conventionalcommits.org/en/v1.0.0/
[prose]: https://raw.githubusercontent.com/upperstream/agent-skills/refs/heads/main/generic/document-standards/SKILL.md
[attribution]: https://raw.githubusercontent.com/upperstream/agent-skills/refs/heads/main/generic/vcs-commit-message-attribution/SKILL.md
