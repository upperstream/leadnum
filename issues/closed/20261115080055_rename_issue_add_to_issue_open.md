---
id: 20261115080055
subject: rename_issue_add_to_issue_open
status: closed
---

# Rename `add` to `open` to create new ticket

Simply rename `add` to `open`.  No backward compatibility is provided.
Update relevant document.

## Resolution

Renamed the creation verb to `open` in command dispatch, help and
instructions.  The old `add` verb is rejected with status `2`, including
its editor forms.  Creation and closure behaviour are otherwise
unchanged.

## Verification

All 134 integration cases pass under sh, dash and bash.  Syntax checks,
ShellCheck and whitespace checks pass.  The `make build` command succeeds
with the executable already up to date.  The `make test` command retains
the same 18 pre-existing licensing failures out of 50 cases.
Independent test and integration reviews found no blocking issues.
Gemini 3.8 Flash approved the updated documentation.
