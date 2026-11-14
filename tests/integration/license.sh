#!/bin/sh
# See LICENSE.txt for licensing terms.
# Exercise the licensing options through the built executable only.

set -eu

fail()
{
	printf '%s\n' "ERROR: $*" >&2
	exit 1
}

# Resolve paths before changing to a disposable working directory.
root=$(CDPATH='' cd -P "$(dirname "$0")/../.." && pwd) || exit 1
program=${1:-$root/leadnum}
[ "$#" -le 1 ] || fail "Usage: sh $0 [executable]"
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
work=$base/leadnum-license.$$
mkdir "$work" || fail "Cannot create test directory: $work"
trap 'rm -rf "$work"' 0
trap 'exit 1' HUP INT TERM
work=$(CDPATH='' cd -P "$work" && pwd) || exit 1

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
	for filename in -L --license --licence; do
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
	for filename in notes.txt -L --license --licence; do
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

licensing()
{
	label=$1
	shift
	check_case "$label" 0 "$work/license" "$work/empty" "$@"
}

for option in -L --license --licence; do
	licensing "$option prints the complete licensing text" "$option"
	licensing "$option repeated prints the text once" "$option" "$option"
	licensing "$option does not rename a positional file" \
		"$option" '03 notes.txt'
	licensing "$option suppresses an earlier invalid option" \
		--not-an-option "$option"
	licensing "$option suppresses a later invalid option" \
		"$option" --not-an-option
	licensing "$option prevents an earlier list-file open" \
		--file=missing-list "$option"
	licensing "$option prevents a later list-file open" \
		"$option" --file=missing-list
	licensing "$option suppresses repeated and mixed selection modes" \
		-f missing-list -f another-list "$option" '03 notes.txt'
	licensing "$option overrides a missing long-option value" \
		--file "$option"

	printf 'leadnum: WARN: Skipping "%s": No matching leading number.\n' \
		"$option" > "$work/warning"
	check_case "$option after -- is a filename" \
		0 "$work/empty" "$work/warning" -- "$option"
	printf 'leadnum: WARN: Skipping "%s": No matching leading number.\n' \
		notes.txt >> "$work/warning"
	check_case "$option after a positional filename is a filename" \
		0 "$work/empty" "$work/warning" notes.txt "$option"
	check_case "$option consumed by -f is an empty list filename" \
		0 "$work/empty" "$work/empty" -f "$option"
	check_case "$option attached to -f is an empty list filename" \
		0 "$work/empty" "$work/empty" "-f$option"
done

licensing 'All three aliases print the text once' -L --license --licence
licensing 'A trailing clustered option does not defeat licensing' -Lv
licensing 'A leading clustered option does not defeat licensing' -vL
licensing 'Repeated clustered licensing options print the text once' -LL
licensing 'A consumed L is not needed for a later licensing request' \
	-fL --license

for option in --license --licence; do
	for suffix in = =yes; do
		argument=$option$suffix
		printf 'leadnum: ERROR: Option "%s" does not take a value.\n' \
			"$argument" > "$work/error"
		check_case "$argument is not a licensing request" \
			255 "$work/empty" "$work/error" "$argument"
	done
done

for option in --licen --licenc; do
	printf 'leadnum: ERROR: Unrecognised option "%s".\n' \
		"$option" > "$work/error"
	check_case "$option is not an accepted abbreviation" \
		255 "$work/empty" "$work/error" "$option"
done

printf '1..%s\n' "$count"
printf '# %s cases; %s failed.\n' "$count" "$failed"
[ "$failed" -eq 0 ]
