#!/bin/sh
# See LICENSE.txt for licensing terms.
# Exercise the version options through the built executable only.

set -eu

fail()
{
	printf '%s\n' "ERROR: $*" >&2
	exit 1
}

# Resolve paths before changing to a disposable working directory.
root=$(CDPATH='' cd -P "$(dirname "$0")/../.." && pwd) || exit 1
program=${1:-$root/leadnum}
# The optional second argument selects incremental version acceptance.
# Omitting it retains every full-contract diagnostic and filename case.
selection=all
case $# in
0|1) ;;
2) [ "$2" = --version-only ] ||
	fail "Usage: sh $0 [executable [--version-only]]"
	selection=--version-only ;;
*) fail "Usage: sh $0 [executable [--version-only]]" ;;
esac
case $program in
/*) ;;
*) program=$PWD/$program ;;
esac
[ -f "$program" ] && [ -x "$program" ] ||
	fail "Executable not found or not executable: $program"

# Never reuse an existing directory, including one from an earlier run.
umask 077
base=${TMPDIR:-$PWD}
work=$base/leadnum-version.$$
mkdir "$work" || fail "Cannot create test directory: $work"
trap 'rm -rf "$work"' 0
trap 'exit 1' HUP INT TERM
work=$(CDPATH='' cd -P "$work" && pwd) || exit 1

# Keep the approved release literal independent of production generators.
printf '%s\n' 'leadnum 0.0.1' > "$work/version"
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
	for filename in notes.txt -V --version V vV -Vh; do
		: > "$case_dir/$filename"
	done
	printf '%s\n' '03 notes.txt' > "$case_dir/list"
	(cd "$case_dir" && find . -print | LC_ALL=C sort) > "$work/before"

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
	for filename in notes.txt -V --version V vV -Vh; do
		if ! cmp "$work/empty" "$case_dir/$filename" >&2; then
			printf '  Fixture changed: %s\n' "$filename" >&2
			ok=0
		fi
	done
	printf '%s\n' '03 notes.txt' > "$work/list"
	if ! cmp "$work/list" "$case_dir/list" >&2; then
		printf '%s\n' '  Filename list was modified.' >&2
		ok=0
	fi
	(cd "$case_dir" && find . -print | LC_ALL=C sort) > "$work/after"
	if ! cmp "$work/before" "$work/after" >&2; then
		printf '%s\n' '  Fixture names were changed.' >&2
		ok=0
	fi
	if [ "$ok" -eq 1 ]; then
		printf 'ok %s - %s\n' "$count" "$name"
	else
		printf 'not ok %s - %s\n' "$count" "$name"
		failed=$((failed + 1))
	fi
}

version_case()
{
	label=$1
	shift
	check_case "$label" 0 "$work/version" "$work/empty" "$@"
}

for option in -V --version; do
	version_case "$option prints the exact version line" "$option"
	version_case "$option repeated prints once" "$option" "$option"
	version_case "$option prevents renaming a positional file" \
		"$option" '03 notes.txt'
	version_case "$option suppresses an earlier invalid option" \
		--not-an-option "$option"
	version_case "$option suppresses a later invalid option" \
		"$option" --not-an-option
	version_case "$option prevents an earlier missing list open" \
		-f missing-list "$option"
	version_case "$option prevents a later missing list open" \
		"$option" --file=missing-list
	version_case "$option prevents processing an existing list" \
		-f list "$option"
	version_case "$option suppresses a later missing -f value" \
		"$option" -f
	version_case "$option overrides a missing --file value" \
		--file "$option"
	version_case "$option overrides an empty --file= value" \
		--file= "$option"
	version_case "$option suppresses repeated and mixed selection modes" \
		-f missing-list -f another-list "$option" '03 notes.txt'
	version_case "$option follows a consumed -- value" -f -- "$option"
	version_case "$option follows a consumed - value" -f - "$option"
	version_case "$option follows a consumed version-looking value" \
		-f --version "$option"
	version_case "$option follows an attached -f value" -fV "$option"

	for licensing in -L --license --licence; do
		version_case "$option overrides earlier $licensing" \
			"$licensing" "$option"
		version_case "$option overrides later $licensing" \
			"$option" "$licensing"
	done
	for help in -h -H --help; do
		check_case "$help overrides earlier $option" \
			0 "$work/help" "$work/empty" "$option" "$help"
		check_case "$help overrides later $option" \
			0 "$work/help" "$work/empty" "$help" "$option"
		version_case "$help after -- cannot override $option" \
			"$option" -- "$help"
		version_case "$help after a filename cannot override $option" \
			"$option" notes.txt "$help"
		version_case "$help after a lone - cannot override $option" \
			"$option" - "$help"
		version_case "$help consumed by -f cannot override $option" \
			"$option" -f "$help"
	done

	# Licensing is a lower-priority sentinel, not a silent fallback.
	check_case "$option after -- does not override licensing" \
		0 "$work/license" "$work/empty" -L -- "$option"
	check_case "$option after a filename does not override licensing" \
		0 "$work/license" "$work/empty" -L notes.txt "$option"
	check_case "$option after a lone - does not override licensing" \
		0 "$work/license" "$work/empty" -L - "$option"
	check_case "$option consumed by -f leaves licensing selected" \
		0 "$work/license" "$work/empty" -L -f "$option"
	check_case "$option attached to -f does not override licensing" \
		0 "$work/license" "$work/empty" -L "-f$option"
	check_case "$option in --file= does not override licensing" \
		0 "$work/license" "$work/empty" -L "--file=$option"
	check_case "$option consumed by -f selects an empty list" \
		0 "$work/empty" "$work/empty" -f "$option"

	if [ "$selection" = all ]; then
		printf 'leadnum: WARN: Skipping "%s": %s\n' \
			"$option" 'No matching leading number.' \
			> "$work/warning"
		check_case "$option after -- is a filename" \
			0 "$work/empty" "$work/warning" -- "$option"
	fi
done

version_case 'Mixed version aliases print the line once' -V --version -V
for cluster in -vV -Vv -kV -Vk -VVV -LV -VL -xV -Vx -vLVk; do
	version_case "$cluster selects version in a short-option cluster" \
		"$cluster"
done
version_case 'Version before -f in a cluster prevents list processing' \
	-Vfmissing-list
version_case 'Help attached to -f in a version cluster is only a value' \
	-Vfh
version_case 'Help attached to a later -f cannot override version' \
	-V -fh
version_case 'Help in a later --file= value cannot override version' \
	--version --file=--help
check_case 'An empty operand stops version after licensing' \
	0 "$work/license" "$work/empty" -L '' -V
version_case 'An empty operand stops help after version' -V '' -h
version_case 'A consumed help-looking cluster does not select help' \
	-f -Vh --version
for cluster in -Vh -hV -VH -HV -LVxh; do
	check_case "$cluster selects help rather than version" \
		0 "$work/help" "$work/empty" "$cluster"
done
for cluster in -vV -VV -LV; do
	check_case "$cluster after -- does not override licensing" \
		0 "$work/license" "$work/empty" -L -- "$cluster"
	check_case "$cluster after a file leaves licensing selected" \
		0 "$work/license" "$work/empty" -L notes.txt "$cluster"
	check_case "$cluster after a lone - does not override licensing" \
		0 "$work/license" "$work/empty" -L - "$cluster"
done
for value in V vV -Vh --version; do
	check_case "The -f$value remainder is only a value" \
		0 "$work/license" "$work/empty" -L "-f$value"
done

for argument in --ver --versio --Version --VERSION --versions \
	--versionV --version= --version=yes --version==V; do
	check_case "$argument cannot override licensing" \
		0 "$work/license" "$work/empty" -L "$argument"
	version_case "$argument before a valid request is suppressed" \
		"$argument" -V
	version_case "$argument after a valid request is suppressed" \
		--version "$argument"
	if [ "$selection" = all ]; then
		case $argument in
		--version=*)
			printf 'leadnum: ERROR: Option "%s" %s\n' \
				"$argument" 'does not take a value.' \
				> "$work/error" ;;
		*)
			printf 'leadnum: ERROR: Unrecognised option "%s".\n' \
				"$argument" > "$work/error" ;;
		esac
		check_case "$argument alone is not a version request" \
			255 "$work/empty" "$work/error" "$argument"
	fi
done

printf '1..%s\n' "$count"
printf '# %s cases; %s failed.\n' "$count" "$failed"
[ "$failed" -eq 0 ]
