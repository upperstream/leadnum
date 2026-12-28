#!/bin/sh
# See LICENSE.txt for licensing terms.
# Exercise the help options through the built executable only.

set -eu

fail()
{
	printf '%s\n' "ERROR: $*" >&2
	exit 1
}

# Resolve paths before changing to a disposable working directory.
root=$(CDPATH='' cd -P "$(dirname "$0")/../.." && pwd) || exit 1
program=${1:-$root/leadnum}
# The optional second argument selects incremental help acceptance only.
# Omitting it retains every full-contract diagnostic and filename case.
selection=all
case $# in
0|1) ;;
2) [ "$2" = --help-only ] ||
	fail "Usage: sh $0 [executable [--help-only]]"
	selection=--help-only ;;
*) fail "Usage: sh $0 [executable [--help-only]]" ;;
esac
case $program in
/*) ;;
*) program=$PWD/$program ;;
esac
[ -f "$program" ] && [ -x "$program" ] ||
	fail "Executable not found or not executable: $program"

# POSIX mkdir, unlike mktemp, is available on every intended test host.
# Never reuse an existing directory, including one left by an earlier run.
umask 077
base=${TMPDIR:-$PWD}
work=$base/leadnum-help.$$
mkdir "$work" || fail "Cannot create test directory: $work"
trap 'rm -rf "$work"' 0
trap 'exit 1' HUP INT TERM
work=$(CDPATH='' cd -P "$work" && pwd) || exit 1

printf '%s\n' \
	'Usage:' \
	'leadnum [-k] [-n] [-v] [--] file ...' \
	'leadnum [-k] [-n] [-v] -f list' \
	'leadnum [-h] [-H] [-L] [-V]' > "$work/help"
cp "$root/LICENSE.txt" "$work/license"
: > "$work/empty"
printf '%s\n' 'Unchanged file contents.' > "$work/contents"
count=0
failed=0

check_case()
{
	name=$1
	expected_status=$2
	expected_stdout=$3
	expected_stderr=$4
	shift 4
	count=$((count + 1))
	case_dir=$work/case.$count
	mkdir "$case_dir"
	cp "$work/contents" "$case_dir/03 notes.txt"
	: > "$case_dir/notes.txt"
	for filename in -h -H --help; do
		: > "$case_dir/$filename"
	done

	status=0
	(cd "$case_dir" && "$program" "$@") < /dev/null \
		> "$work/stdout" 2> "$work/stderr" || status=$?
	ok=1
	if [ "$status" -ne "$expected_status" ]; then
		printf '  Expected status %s; got %s.\n' \
			"$expected_status" "$status" >&2
		ok=0
	fi
	if ! cmp "$expected_stdout" "$work/stdout" >&2; then
		printf '%s\n' '  Unexpected standard output.' >&2
		ok=0
	fi
	if ! cmp "$expected_stderr" "$work/stderr" >&2; then
		printf '%s\n' '  Unexpected standard error.' >&2
		ok=0
	fi
	if ! cmp "$work/contents" "$case_dir/03 notes.txt" >&2; then
		printf '%s\n' '  Source file was renamed or modified.' >&2
		ok=0
	fi
	if [ -f "$case_dir/3 notes.txt" ]; then
		printf '%s\n' '  A rename destination was created.' >&2
		ok=0
	fi
	for filename in notes.txt -h -H --help; do
		if ! cmp "$work/empty" "$case_dir/$filename" >&2; then
			printf '  Fixture changed: %s\n' "$filename" >&2
			ok=0
		fi
	done
	if [ "$ok" -eq 1 ]; then
		printf 'ok %s - %s\n' "$count" "$name"
	else
		printf 'not ok %s - %s\n' "$count" "$name"
		failed=$((failed + 1))
	fi
}

help_case()
{
	label=$1
	shift
	check_case "$label" 0 "$work/help" "$work/empty" "$@"
}

for option in -h -H --help; do
	help_case "$option prints the exact help text" "$option"
	help_case "$option repeated prints the text once" "$option" "$option"
	help_case "$option ignores a following positional filename" \
		"$option" '03 notes.txt'
	help_case "$option suppresses an earlier invalid option" \
		--not-an-option "$option"
	help_case "$option suppresses a later invalid option" \
		"$option" --not-an-option
done

help_case 'An invocation without arguments prints help'
help_case 'A repeated mixed pair of aliases prints the text once' \
	-h --help

help_case '-vh prints the help text' -vh
help_case '-hv prints the help text' -hv
help_case '-nH prints the help text' -nH
help_case '-Hn prints the help text' -Hn
help_case '-H -h prints the help text' -H -h

for option in -h -H --help; do
	for version in -V --version; do
		help_case "$option takes precedence over $version" \
			"$option" "$version"
		help_case "$version before $option is overridden by help" \
			"$version" "$option"
		help_case "$option overrides version and licensing together" \
			-L "$version" "$option"
		help_case "$option wins before version and licensing" \
			"$option" "$version" --license
	done
	help_case "$option takes precedence over --license" \
		"$option" --license
	help_case "--license before $option is overridden by help" \
		--license "$option"
done

# Licensing is an implemented, lower-priority sentinel.  It lets these
# negative selection cases assert the parser boundary without requiring
# rename operations, list processing or invalid-option diagnostics.
for option in -h -H --help; do
	check_case "$option after -- does not override licensing" \
		0 "$work/license" "$work/empty" -L -- "$option"
	check_case "$option after a filename does not override licensing" \
		0 "$work/license" "$work/empty" -L notes.txt "$option"
	check_case "$option after a lone - does not override licensing" \
		0 "$work/license" "$work/empty" -L - "$option"
	check_case "$option consumed by -f does not override licensing" \
		0 "$work/license" "$work/empty" -L -f "$option"
	check_case "$option attached to -f does not override licensing" \
		0 "$work/license" "$work/empty" -L "-f$option"
	check_case "$option in --file= does not override licensing" \
		0 "$work/license" "$work/empty" -L "--file=$option"
	help_case "$option remains an option after a consumed -f value" \
		-f --help "$option"
	help_case "$option remains an option after a consumed -- value" \
		-f -- "$option"
	help_case "$option prevents opening a missing list" \
		-f missing-list "$option"
	help_case "$option suppresses a later missing -f value" \
		"$option" -f
	help_case "$option overrides a missing --file value" \
		--file "$option"
	help_case "$option suppresses repeated and mixed selection modes" \
		-f missing-list -f another-list "$option" '03 notes.txt'
	help_case "$option overrides an earlier invalid help value" \
		--help=yes "$option"
	help_case "$option overrides a later invalid help value" \
		"$option" --help=
done

for cluster in -vH -Hv -hHh -Lh -HL -Vh -hV -xh -Hx; do
	help_case "$cluster selects help from a short-option cluster" \
		"$cluster"
done
help_case 'Help before -f in a cluster prevents list processing' \
	-hfmissing-list
help_case 'Help after an attached -f value remains an option' -fh -H

for cluster in -vh -Hv -hH; do
	check_case "$cluster after -- does not override licensing" \
		0 "$work/license" "$work/empty" -L -- "$cluster"
	check_case "$cluster after a filename does not override licensing" \
		0 "$work/license" "$work/empty" -L notes.txt "$cluster"
done
for argument in h H vh --help; do
	check_case "The -f$argument cluster remainder is a value" \
		0 "$work/license" "$work/empty" -L "-f$argument"
done
for argument in --hel --Help --helpful --help= --help=yes --help==h; do
	check_case "$argument is not help and cannot override licensing" \
		0 "$work/license" "$work/empty" -L "$argument"
done

# Keep the intended full CLI checks enabled by default.  The incremental
# selection omits these diagnostics, not the help-selection regressions.
if [ "$selection" = all ]; then
	for argument in --help= --help=yes; do
		printf 'leadnum: ERROR: Option "%s" does not take a value.\n' \
			"$argument" > "$work/error"
		check_case "$argument is not a help request" \
			255 "$work/empty" "$work/error" "$argument"
	done

	printf 'leadnum: WARN: Skipping "%s": No matching leading number.\n' \
		'--help' > "$work/warning"
	check_case '--help after -- is a filename, not a help request' \
		0 "$work/empty" "$work/warning" -- --help
fi

printf '1..%s\n' "$count"
printf '# %s cases; %s failed.\n' "$count" "$failed"
[ "$failed" -eq 0 ]
