# leadnum — accepted leading-number syntax

This document is authoritative for acceptable filenames to rename,
number matching, and canonical output.

Links to `SPEC.md` refer to the source tree, not an installed file.

Supplied pathnames must satisfy the
[pathname encoding requirements](../SPEC.md#pathname-encoding) before
number matching.  Invalid encoding is an error, not an unmatched
numeric prefix.

A filename matches if it begins with a number token, an optional
separator, then the remainder of the name (basename + extension).
The number token is rewritten to a canonical numeric form followed
by one SPACE (U+0020).  The remainder is left unchanged.

Canonical numeric form is unpadded ASCII digits for each digit run,
retaining an ASCII full stop between decimal runs and an ASCII
hyphen-minus between range runs.

Canonical result:

    <canonical-numeric-form><U+0020><remainder>

Example: `③．third_section.txt` → `3 third_section.txt`

---

## 1. Number token

Exactly one of the following, at the start of the filename.

### 1.1 Digit run

One or more decimal digits in either script, with no mixing inside
one run:

| Script | Code points | Example |
|--------|-------------|---------|
| ASCII | `U+0030`–`U+0039` | `3`, `03`, `12` |
| Fullwidth | `U+FF10`–`U+FF19` | `３`, `０３`, `１２` |

Each digit run is canonicalised as a string of ASCII digits.
Leading zeroes in the source are discarded
(`03` → `3`).  A run of all zeroes is `0`.
There is no numeric maximum.
A mixed-script sequence such as `3３` is not one digit run.  It
does not match by taking only the leading same-script digits.

An integral digit run followed immediately by U+002E FULL STOP and a
second digit run is a decimal number.  The full stop is the ASCII
character `.` regardless of the current locale.  For example,
`3.5 report.txt` begins with the numeric token `3.5`, followed by a
space and the prose `report.txt`.

An integral digit run followed immediately by U+002D HYPHEN-MINUS and
a second digit run is a range number.  For example, `3-5 sections.txt`
begins with the range number `3-5`.

### 1.2 Single-character numeric forms

One code point representing an Arabic numeral in an encircled form or
in a form that includes a full stop.  Parenthesised Arabic numeral
forms are also recognised.  Forms using non-Arabic numeral characters
are not recognised.  Unicode 9.0 is the baseline for these forms.
The accepted set is exactly the code points listed below:

| Kind | Range / examples | Value |
|------|------------------|-------|
| Circled 1–20 | `①`–`⑳` (`U+2460`–`U+2473`) | 1–20 |
| Circled 0 | `⓪` (`U+24EA`) | 0 |
| Circled 21–35 | `㉑`–`㉟` (`U+3251`–`U+325F`) | 21–35 |
| Circled 36–50 | `㊱`–`㊿` (`U+32B1`–`U+32BF`) | 36–50 |
| Parenthesised 1–20 | `⑴`–`⒇` (`U+2474`–`U+2487`) | 1–20 |
| Number + full stop | `⒈`–`⒛` (`U+2488`–`U+249B`) | 1–20 |
| Double circled 1–10 | `⓵`–`⓾` (`U+24F5`–`U+24FE`) | 1–10 |
| Negative circled 0 | `⓿` (`U+24FF`) | 0 |
| Dingbat negative circled 1–10 | `❶`–`❿` (`U+2776`–`U+277F`) | 1–10 |
| Dingbat circled sans-serif 1–10 | `➀`–`➉` (`U+2780`–`U+2789`) | 1–10 |
| Dingbat negative sans-serif 1–10 | `➊`–`➓` (`U+278A`–`U+2793`) | 1–10 |
| Negative circled 11–20 | `⓫`–`⓴` (`U+24EB`–`U+24F4`) | 11–20 |

A single-character form is the whole number token.  It must not be
followed by extra digits that would extend the same number
(`③3…` is not a valid token).

The code points and numeric values listed above are exhaustive.
Unicode library classification must not add other accepted forms.

---

## 2. Wrappers

Optional enclosure around a numeric form (section 1.1 only).
Single-character forms (section 1.2) are already wrapped and must
not take another wrapper.

A wrapper is a matching pair immediately around the numeric form, with
no other characters inside except the numeric form.

| Open | Close | Notes |
|------|-------|-------|
| `(` `U+0028` | `)` `U+0029` | ASCII |
| `（` `U+FF08` | `）` `U+FF09` | Fullwidth |
| `[` `U+005B` | `]` `U+005D` | ASCII square |
| `［` `U+FF3B` | `］` `U+FF3D` | Fullwidth square |
| `【` `U+3010` | `】` `U+3011` | Black lenticular |
| `〔` `U+3014` | `〕` `U+3015` | Tortoise shell |

Rules:

- Open and close must be the same kind (do not mix `(` with `）`).
- No space inside the wrapper: `(3)` yes, `( 3 )` no.
- A closing mark after a numeric form is part of that form, not a
  separator.  It is removed in canonical output: `3)` becomes `3`.

---

## 3. Separator

Optional string between the number token (plus wrapper, if any)
and the remainder.

At most one separator class is used.  It may be empty
(number glued to the basename: `3notes.txt`).

### 3.1 Allowed separator characters

One occurrence of any of:

| Character | Code | Name |
|-----------|------|------|
| (empty) | — | no separator |
| SPACE | `U+0020` | ASCII space |
| NO-BREAK SPACE | `U+00A0` | |
| IDEOGRAPHIC SPACE | `U+3000` | fullwidth space |
| `.` | `U+002E` | FULL STOP |
| `．` | `U+FF0E` | FULLWIDTH FULL STOP |
| `。` | `U+3002` | IDEOGRAPHIC FULL STOP |
| `、` | `U+3001` | IDEOGRAPHIC COMMA |
| `・` | `U+30FB` | KATAKANA MIDDLE DOT |
| `-` | `U+002D` | HYPHEN-MINUS |
| `－` | `U+FF0D` | FULLWIDTH HYPHEN-MINUS |
| `—` | `U+2014` | EM DASH |
| `–` | `U+2013` | EN DASH |
| `_` | `U+005F` | LOW LINE |
| `:` | `U+003A` | COLON |
| `：` | `U+FF1A` | FULLWIDTH COLON |

### 3.2 Trailing space after punctuation

A punctuation separator from §3.1 may be followed by one
whitespace character (`U+0020`, `U+00A0`, or `U+3000`).

Valid: `3. third`, `3．third`, and `3、 third`.

Not valid as a single separator: two punctuation marks
(`3.-third`) or two spaces (`3  third`).  Those files do not
match.  A shorter separator is not tried, so `3.-third` is not
parsed as `3` plus remainder `.-third` or as `3.` plus remainder
`-third`.  Two spaces are an illegal separator; `3  third` is not
parsed as already canonical.

### 3.3 Number-period characters

The forms `⒈`–`⒛` already include a stop.  They take no extra `.` / `．`.
They may still take a following space: `⒊ third_section.txt`.

### 3.4 Separator and remainder examples

These examples apply the longest separator allowed by §3.2 and the
rejection rules in §5.  The remainder is not inspected for further
numbers.

- `3notes.txt` → `3 notes.txt` (empty separator; remainder begins
  with a letter).
- `3.file.txt` → `3 file.txt` (full stop separator).
- `3. file.txt` → `3 file.txt` (full stop and one space).
- `3.-third` does not match (two punctuation marks).
- `3. -third` → `3 -third` (full stop and one space; remainder
  begins with a hyphen).
- `3  third` does not match (two spaces).
- `3 5 notes.txt` → `3 5 notes.txt` (space separator; remainder
  begins with a digit).  The name is already canonical.
- `3. 5 notes.txt` → `3 5 notes.txt` (full stop and one space;
  remainder begins with a digit).
- `3.5 notes.txt` is a decimal number, not a separator before a
  digit, and is already canonical.
- `3-5 notes.txt` is a range number and is already canonical.
- `3–5 notes.txt` → `3 5 notes.txt` (en dash is a separator, not
  a range operator).
- `3No.4.txt` → `3 No.4.txt` (empty separator; number-like text
  in the remainder is left unchanged).

---

## 4. Remainder

Everything after the number token + wrapper + separator.

- Must be non-empty after rewrite (a file named only `3` or `③`
  is not rewritten).
- Not inspected for further numbers.
- Extension is part of the remainder (`3.file.txt` with separator
  `.` would be ambiguous; the first `.` after the digits is the
  separator, remainder is `file.txt`).  Prefer space or no-dot
  forms when the basename itself starts with a dotted token.

---

## 5. Match grammar (informal)

    filename     := number_token separator? remainder
    number_token := numeric_form close_parenthesis? | wrapped_numeric_form
                   | enclosed_number
    numeric_form := decimal_number | range_number | digit_run
    digit_run    := (ASCII_DIGIT+ | FULLWIDTH_DIGIT+)
    decimal_number := digit_run "." digit_run
    range_number := digit_run "-" digit_run
    wrapped_numeric_form := WRAP_OPEN numeric_form WRAP_CLOSE ; same kind
    close_parenthesis := ")" | "）"
    separator    := SEP | SEP WS | WS | ε
    remainder    := any non-empty string

The number token is the longest match from the start of the
filename.  If several token parses exist, prefer wrapper+digits
over digits-only.  The separator is then the longest form allowed
by §3.2.

Rejection rules override every otherwise valid fallback parse.
After that token and separator, the next character is checked for
an illegal continuation.  If one is present, the filename does not
match.  A shorter token or a shorter separator is not tried.

Illegal continuations are:

- A punctuation character from §3.1 immediately after a punctuation
  separator, for example `3.-third`.
- A whitespace character from §3.1 immediately after a whitespace
  separator, for example `3  third`.
- A digit of the other script immediately after a digit run, for
  example `3３`.
- A non-ASCII range character immediately after a digit run, for
  example `3〜5` and `3〜third`.  WAVE DASH (`U+301C`) and
  FULLWIDTH TILDE (`U+FF5E`) are such characters.  ASCII
  hyphen-minus remains the only range operator in §1.1.
- An ordinal postfix immediately after an ASCII digit run, for
  example `3rd` and `3rdfile.txt`.

An ordinal postfix is one of `st`, `nd`, `rd`, or `th`, matched
without regard to case and without linguistic pairing.  If it
follows an ASCII digit run immediately, the filename has no number
part, whatever follows the postfix.

Glued forms such as `3notes.txt` still match, because the remainder
begins with a letter that is not an ordinal postfix.

---

## 6. Output

    output := canonical_numeric_form  U+0020  remainder

The `canonical_numeric_form` uses unpadded ASCII digits for each digit
run, with an ASCII full stop retained between decimal runs and an ASCII
hyphen-minus retained between range runs.
Digit runs are canonicalised as strings; they are not converted to
machine integers, and there is no numeric maximum.

- Every digit run is converted to unpadded ASCII digits.
- Decimal full stops and range hyphens are retained: `3.5 report.txt`
  remains `3.5 report.txt`, and `(3-5) articles.txt` becomes
  `3-5 articles.txt`.
- No padding, no fullwidth digits, no wrapper, and no trailing closing
  parenthesis.
- If the result equals the current name, do not rename.

---

## 7. Out of scope (do not match)

- Roman numerals (`III`, `ⅲ`, `Ⅲ`)
- Kanji / Hangzhou numerals (`三`, `参`)
- A digit run immediately followed by a non-ASCII range character,
  with or without a second number, for example `3〜5` and
  `3〜third`.  WAVE DASH (`U+301C`) and FULLWIDTH TILDE (`U+FF5E`)
  are such characters.  The filename has no number part.
- Prefix words (`第3`, `No.3`, `#3`, `n.3`)
- Mixed scripts in one run (`3３`).  This is not parsed as `3` plus
  remainder `３`.
- Two punctuation marks or two whitespace characters used as a
  separator (`3.-third`, `3  third`)
- An ASCII digit run followed immediately by an ordinal postfix
  (`st`, `nd`, `rd`, or `th`).  Matching ignores case and does not
  require linguistic pairing.  The filename has no number part,
  whatever follows the postfix (`3rd`, `3rd.`, `3rd file.txt`,
  `3rdfile.txt`).
- Wrapper with inner space (`( 3 )`)
- Superscript / subscript digits (`³`, `₃`)
