# Diagnostic catalogue

This catalogue defines the exact input, processing, output, and skip
diagnostics required by the [program specification](../SPEC.md).  The
specification defines error conditions, exit statuses, continuation,
and quoting.  Apply this catalogue with those requirements, including
the fatal-output-failure and first-error rules.

Links to `SPEC.md` refer to the source tree, not an installed file.

## Representation

Every template below includes its complete prefix and final full stop.
Emit one line feed after the expanded template.  Do not append help
hints, summaries, native message text, or extra punctuation.

Placeholders have these meanings:

* `{path}`, `{old}`, `{new}`, and `{argument}` are complete quoted
  fields rendered with the approved escaping rules.  Do not add
  another pair of quotes.
* `{flag}` is the quoted unrecognised short-option character.
* `{line}` is the one-based logical record number in decimal, without
  padding.  Count ignored comment and blank lines.  CRLF is one
  terminator; a BOM does not add a line.
* `{reason}` is a cause description below without a final full stop.
* `{source}` is the quoted list-file pathname.

Do not print entire malformed list records.  The source and line
number identify the rejected record without enormous diagnostics
for overlong lines.

## Command-line errors

### CLI-01: Unrecognised long option

    leadnum: ERROR: Unrecognised option {argument}.

Use the original token, not an expanded or repaired option name.

### CLI-02: Unrecognised short option

    leadnum: ERROR: Unrecognised short option {flag} in {argument}.

This identifies both the character and its original cluster.

### CLI-03: Missing short-option value

    leadnum: ERROR: Short option "f" in {argument} requires a value.

### CLI-04: Missing long-option value delimiter

    leadnum: ERROR: Option {argument} requires a value separated by "=".

This covers a bare `--file`.  Do not consume the next argument.

### CLI-05: Empty long-option value

    leadnum: ERROR: Option {argument} requires a non-empty value.

This covers `--file=`.  It does not introduce a new short-option
empty-value rule.

### CLI-06: Value supplied to an argumentless option

    leadnum: ERROR: Option {argument} does not take a value.

Use the original token, such as `--help=yes` or `--help=`.
These malformed forms do not request informational output.

### CLI-07: Repeated list-file option

    leadnum: ERROR: Option "-f" or "--file" may be given only once.

### CLI-08: Mixed selection modes

    leadnum: ERROR: Cannot combine positional filenames with "-f" or "--file".

### CLI-09: Processing options without any input selection

    leadnum: ERROR: No filenames or filename list specified.

Use status `22` for invocations such as `leadnum -v` or
`leadnum --` with no input selection.  Genuine
invocation without arguments still prints help and returns `0`.
An empty list selected through `-f` retains its settled behaviour.

## Entry preparation and allocation errors

### PREP-01: Entry-list limit exceeded

    leadnum: ERROR: Entry list exceeds the limit of 1024 entries.

### PREP-02: Allocation failure

    leadnum: ERROR: Memory allocation failed.

Use this allocation-independent literal at every allocation-failure
site.  Do not allocate memory merely to construct this diagnostic.
The fatal-error and first-error rules remain unchanged.

### PREP-03: Invalid supplied POSIX pathname encoding

    leadnum: ERROR: Invalid UTF-8 in pathname {path}.

### PREP-04: Invalid supplied native Windows pathname encoding

    leadnum: ERROR: Invalid UTF-16 in pathname {path}.

### PREP-05: Invalid POSIX list-file pathname encoding

    leadnum: ERROR: Invalid UTF-8 in filename-list pathname {path}.

### PREP-06: Invalid native Windows list-file pathname encoding

    leadnum: ERROR: Invalid UTF-16 in filename-list pathname {path}.

### PREP-07: Pathname conversion failure

    leadnum: ERROR: Cannot convert pathname {path}: {reason}.

Distinguish an encoding failure from a different underlying cause,
such as allocation failure.  Apply the existing cause-based status
and fatal-error rules rather than treating every conversion failure
as malformed encoding.

### PREP-08: Parent-directory resolution failure

    leadnum: ERROR: Cannot resolve parent directory of {path}: {reason}.

## List-source errors

### LIST-01: List-file open failure

    leadnum: ERROR: Cannot open filename list {source}: {reason}.

### LIST-02: List-file read failure

    leadnum: ERROR: Cannot read filename list {source}: {reason}.

### LIST-03: Standard-input read failure

    leadnum: ERROR: Cannot read filename list from standard input: {reason}.

### LIST-04: Malformed UTF-8 in a list file

    leadnum: ERROR: Filename list {source}, line {line}: Invalid UTF-8.

### LIST-05: Malformed UTF-8 in standard input

    leadnum: ERROR: Filename list from standard input, line {line}: Invalid UTF-8.

### LIST-06: Embedded NUL in a list file

    leadnum: ERROR: Filename list {source}, line {line}: Embedded NUL byte.

### LIST-07: Embedded NUL in standard input

    leadnum: ERROR: Filename list from standard input, line {line}: Embedded NUL byte.

### LIST-08: Overlong record in a list file

    leadnum: ERROR: Filename list {source}, line {line}: Line exceeds 4096 bytes excluding its terminator.

### LIST-09: Overlong record in standard input

    leadnum: ERROR: Filename list from standard input, line {line}: Line exceeds 4096 bytes excluding its terminator.

## Entry-processing errors

### ENTRY-01: Source inspection failure

    leadnum: ERROR: Cannot inspect source {path}: {reason}.

### ENTRY-02: Directory supplied as a rename input

    leadnum: ERROR: Cannot process {path}: Is a directory.

### ENTRY-03: Destination inspection failure

    leadnum: ERROR: Cannot inspect destination {new} for {old}: {reason}.

A missing final destination does not trigger this diagnostic.

### ENTRY-04: Existing regular-file destination

    leadnum: ERROR: Cannot rename {old} to {new}: Destination already exists as a regular file.

### ENTRY-05: Other prohibited existing destination type

    leadnum: ERROR: Cannot rename {old} to {new}: Destination is neither a regular file nor a symbolic link.

### ENTRY-06: Native rename failure

    leadnum: ERROR: Cannot rename {old} to {new}: {reason}.

This includes rejection of single-operation destination-link
replacement and failures caused by filesystem races.  Do not claim
that the destination was changed or that a rollback was performed.

## Output errors

### OUTPUT-01: Standard-output write failure

    leadnum: ERROR: Cannot write standard output: {reason}.

### OUTPUT-02: Standard-output flush failure

    leadnum: ERROR: Cannot flush standard output: {reason}.

Attempt the applicable diagnostic once on standard error, checking
and flushing it.  A standard-error write or flush failure stops work
without any further diagnostic attempt.  Do not redirect diagnostics
to standard output.  Preserve the first recorded error's status.
These rules apply to informational output as well as processing.

## Successful-skip warnings

### WARN-01: Unsupported source type

    leadnum: WARN: Skipping {path}: Unsupported file type.

Directories remain errors, not successful skips.

### WARN-02: Hidden entry

    leadnum: WARN: Skipping {path}: Marked hidden by filesystem attributes.

### WARN-03: Already canonical

    leadnum: WARN: Skipping {path}: Already in canonical form.

### WARN-04: No matching numeric prefix

    leadnum: WARN: Skipping {path}: No matching leading number.

Warnings do not change the exit status.  Emit one warning per skipped
entry regardless of verbose mode.  Do not warn for deduplicated
entries, ignored valid list lines, or an empty valid list.

## Fixed cause descriptions

Choose these strings by the actual native cause, not by the final
exit status.  Do not add native codes to these recognised reasons.
In particular, status `1` alone does not select the EPERM wording.

    EPERM          Operation not permitted
    ENOENT         No such file or directory
    EIO            Input/output failure
    E2BIG          Argument list too long
    ENOMEM         Memory allocation failed
    EACCES         Permission denied
    EEXIST         File exists
    ENOTDIR        A directory component is not a directory
    EISDIR         Is a directory
    EINVAL         Invalid argument
    ENOSPC         No space left on device
    EROFS          Read-only filesystem
    EPIPE          Broken pipe
    ENAMETOOLONG   Pathname or component exceeds a platform limit
    EILSEQ         Invalid pathname encoding

For an unmapped native cause, use the corresponding form below.
The placeholders `NAME` and `CODE` are not user-supplied prose.
Use an available native symbolic constant name for `NAME` and the
original native numeric value in decimal for `CODE`.

    Native error NAME (errno CODE)
    Native error (errno CODE)
    Native error NAME (Windows error CODE)
    Native error (Windows error CODE)

Use the form without `NAME` when no symbolic name is available.
Do not invent a symbolic name or substitute leadnum's exit status
for the native error value.  Capture the native cause before other
operations can change it.  These numbers may vary between platforms.

## Diagnostic-selection rules

Apply these rules together with the specification's first-error and
fatal-error requirements.

1. Apply the already settled informational-option precedence first.
   If an informational request wins, suppress all deferred command-line
   diagnostics and perform no file processing.  Output failures remain
   errors; informational success requires successful writes and flush.
2. Otherwise emit only the first command-line syntax diagnostic in
   option-scanning order, then stop with status `255`.  Do not also
   report selection-mode conflicts from that invocation.
3. If syntax is valid, reject a repeated list-file option first, then
   mixed selection modes, then absence of any input selection.  Emit
   one diagnostic and stop with status `22`.  Repetition occurs in
   the option prefix, before positional filenames are accepted.
4. For a completed filename-list record violating multiple checks,
   select overlong-record status `38` first, otherwise embedded-NUL
   status `22`, otherwise malformed-UTF-8 status `42`.  Emit one
   diagnostic for that record.  With `-k`, consume the rest of an
   overlong record before moving to the next record.
5. After source inspection succeeds, reject directories before
   considering skip warnings.  Skip unsupported file types before
   checking hiddenness.  For eligible types, check hiddenness before
   number matching.  Matching failure selects WARN-04; a successful
   match whose output is unchanged selects WARN-03.
6. Continue to report subsequent recoverable entry or list-record
   errors only with `-k`.  Report a later fatal error even if another
   error already determines the exit status.  Do not emit an extra
   end-of-run summary or repeat an earlier diagnostic.  If writing or
   flushing standard error fails, stop without further diagnostics.
7. Output-write and output-flush failures are fatal even with `-k`.
   Check and flush each diagnostic and verbose rename line before
   continuing.  Use OUTPUT-01 or OUTPUT-02 for a standard-output
   failure, according to the operation that detected it.  On POSIX
   targets, ignore `SIGPIPE` and handle broken pipes as output errors.
   Do not roll back completed renames.

## Remaining scope

This catalogue covers the input, processing, output, and skip
conditions currently specified by the project.  Help text and
version-output contents are defined in [SPEC.md](../SPEC.md).
