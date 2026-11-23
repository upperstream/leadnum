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
# The optional second argument selects incremental licensing acceptance.
# Omitting it retains every full-contract diagnostic and filename case.
selection=all
case $# in
0|1) ;;
2) [ "$2" = --licensing-only ] ||
	fail "Usage: sh $0 [executable [--licensing-only]]"
	selection=--licensing-only ;;
*) fail "Usage: sh $0 [executable [--licensing-only]]" ;;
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
work=$base/leadnum-license.$$
mkdir "$work" || fail "Cannot create test directory: $work"
trap 'rm -rf "$work"' 0
trap 'exit 1' HUP INT TERM
work=$(CDPATH='' cd -P "$work" && pwd) || exit 1

cp "$root/LICENSE.txt" "$work/license"
printf '%s\n' 'leadnum 0.0.1' > "$work/version"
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

silent_case()
{
	label=$1
	shift
	check_case "$label" 0 "$work/empty" "$work/empty" "$@"
}

help_case()
{
	label=$1
	shift
	check_case "$label" 0 "$work/help" "$work/empty" "$@"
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

	# Filename diagnostics belong to the full CLI, not this slice.
	if [ "$selection" = all ]; then
		printf 'leadnum: WARN: Skipping "%s": %s\n' \
			"$option" 'No matching leading number.' \
			> "$work/warning"
		check_case "$option after -- is a filename" \
			0 "$work/empty" "$work/warning" -- "$option"
		printf 'leadnum: WARN: Skipping "%s": %s\n' \
			notes.txt 'No matching leading number.' \
			>> "$work/warning"
		check_case \
			"$option after a positional filename is a filename" \
			0 "$work/empty" "$work/warning" notes.txt "$option"
	fi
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

# Version selection must defeat licensing in either order, but only
# when the version request belongs to the option prefix.
for version in -V --version; do
	check_case "$version alone prints version, not silent fallback" \
		0 "$work/version" "$work/empty" "$version"
	for option in -L --license --licence; do
		check_case "$version overrides earlier $option" \
			0 "$work/version" "$work/empty" "$option" "$version"
		check_case "$version overrides later $option" \
			0 "$work/version" "$work/empty" "$version" "$option"
		licensing "$version after -- cannot override $option" \
			"$option" -- "$version"
		licensing "$version after a filename cannot override $option" \
			"$option" notes.txt "$version"
		licensing "$version consumed by -f cannot override $option" \
			"$option" -f "$version"
	done
done
for cluster in -LV -VL -vLV; do
	check_case "$cluster selects version rather than licensing" \
		0 "$work/version" "$work/empty" "$cluster"
done

# Keep the intended diagnostics enabled by default.  Only the explicit
# incremental selection expects silent fallback instead of processing.
if [ "$selection" = all ]; then
	for option in --license --licence; do
		for suffix in = =yes; do
			argument=$option$suffix
			printf 'leadnum: ERROR: Option "%s" %s\n' \
				"$argument" 'does not take a value.' \
				> "$work/error"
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
else
	printf '%s\n' \
		'Usage:' \
		'leadnum [-k] [-v] [--] file ...' \
		'leadnum [-k] [-v] -f list' \
		'leadnum [-h] [-H] [-L] [-V]' > "$work/help"

	# No processing or general diagnostics in this slice.
	# These cases still require success, empty stderr and intact fixtures.
	for argument in notes.txt '03 notes.txt' missing-file '' - -- \
		-k -v -kv --keep-going --verbose \
		-x '-?' --not-an-option --licen --licenc --License --LICENCE \
		--licensing --license= --license=yes --licence= --licence=yes \
		--license==L --licenseL --licenceL --help= --help=yes \
		--file --file= -f; do
		silent_case "$argument alone has silent fallback" "$argument"
	done
	silent_case 'Several ordinary filenames have silent fallback' \
		notes.txt '03 notes.txt' missing-file
	silent_case 'Processing flags with a file have silent fallback' \
		-k -v --keep-going --verbose '03 notes.txt'
	silent_case 'An attached missing list is not opened' -fmissing-list
	silent_case 'A separate missing list is not opened' -f missing-list
	silent_case 'A long missing list is not opened' --file=missing-list
	silent_case 'A stdin list has silent fallback' -f -
	silent_case 'Repeated list selection has silent fallback' \
		-f missing-list -f another-list '03 notes.txt'

	for option in -L --license --licence; do
		silent_case "$option after -- is not recognised" -- "$option"
		silent_case "$option after a filename is not recognised" \
			notes.txt "$option"
		silent_case "$option after a lone - is not recognised" \
			- "$option"
		silent_case "$option in --file= is only a value" \
			"--file=$option"
		licensing "$option stays selected before --" "$option" -- -h
		licensing "$option stays selected before a filename" \
			"$option" notes.txt --help
		licensing "$option stays selected before a lone -" \
			"$option" - -H
		licensing "$option remains after a consumed -- value" \
			-f -- "$option"
		licensing "$option remains after a consumed - value" \
			-f - "$option"
		licensing "$option remains after an attached -f value" \
			-fL "$option"
		licensing "$option suppresses a later missing -f value" \
			"$option" -f
		licensing "$option follows a missing --file= value" \
			--file= "$option"
		for help in -h -H --help; do
			help_case "$help overrides earlier $option" \
				"$option" "$help"
			help_case "$help overrides later $option" \
				"$help" "$option"
		done
	done

	for cluster in -vL -kL -Lk -LLL -xL -Lx -vLk \
		-Lfmissing-list -vLfL; do
		licensing "$cluster recognises licensing in a cluster" \
			"$cluster"
	done
	for cluster in -Lv -vL -xL -LL; do
		silent_case "$cluster after -- is not recognised" -- "$cluster"
		silent_case "$cluster after a filename is not recognised" \
			notes.txt "$cluster"
		silent_case "$cluster after a lone - is not recognised" \
			- "$cluster"
	done
	for value in L vL --license --licence --help -Lh; do
		silent_case "The -f$value remainder is only a value" "-f$value"
	done
	silent_case 'A separate help-looking value is not help' -f --help
	silent_case 'A consumed licensing token does not resume after a file' \
		-f -L notes.txt --licence
	licensing 'A bare --file does not consume licensing' --file -L
	licensing 'An invalid licensing value does not defeat a valid alias' \
		--license=yes --licence
	licensing 'A later invalid licensing value does not defeat an alias' \
		-L --licence=

	help_case 'An invocation without arguments still prints help'
	for cluster in -Lh -hL -LH -HL -Lxh; do
		help_case "$cluster selects help rather than licensing" \
			"$cluster"
	done
	help_case 'Help after an attached -f value is recognised' \
		-fL --help
	help_case 'Help after a separate -f value is recognised' \
		-f --license -H
fi

printf '1..%s\n' "$count"
printf '# %s cases; %s failed.\n' "$count" "$failed"
[ "$failed" -eq 0 ]
