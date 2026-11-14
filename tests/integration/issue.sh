#!/bin/sh
# See LICENSE.txt for licensing terms.
# Exercise help and prompted ticket creation through the real script.

set -eu

fail()
{
	printf '%s\n' "ERROR: $*" >&2
	exit 1
}

# Resolve paths before changing to a disposable working directory.
root=$(CDPATH='' cd -P "$(dirname "$0")/../.." && pwd) || exit 1
program=${1:-$root/tools/issue.sh}
issue_shell=${ISSUE_SHELL:-sh}
original_path=$PATH
[ "$#" -le 1 ] || fail "Usage: sh $0 [script]"
case $program in
/*) ;;
*) program=$PWD/$program ;;
esac
[ -f "$program" ] || fail "Script not found: $program"
command -v "$issue_shell" > /dev/null 2>&1 ||
	fail "Shell not found: $issue_shell"

# Never reuse an existing directory or write fixtures in the repository.
[ -n "${TMPDIR:-}" ] || fail 'TMPDIR must name a disposable directory.'
umask 077
work=$TMPDIR/leadnum-issue.$$
mkdir "$work" || fail "Cannot create test directory: $work"
trap 'rm -rf "$work"' 0
trap 'exit 1' HUP INT TERM
work=$(CDPATH='' cd -P "$work" && pwd) || exit 1
LC_ALL=C
export LC_ALL
mkdir "$work/bin"
cat > "$work/bin/date" <<'EOF'
#!/bin/sh
set -eu
printf '%s %s\n' "${TZ-unset}" "$*" >> "$ISSUE_DATE_LOG"
if [ "${TZ-unset}" != UTC ] || [ "$#" -ne 1 ] ||
	[ "$1" != '+%Y%m%d%H%M%S' ]; then
	printf '%s\n' 'Expected TZ=UTC date +%Y%m%d%H%M%S.' >&2
	exit 1
fi
printf '%s\n' 20261114132800
EOF
chmod +x "$work/bin/date"
count=0
failed=0

new_case()
{
	name=$1
	count=$((count + 1))
	case_home=$work/case.$count
	case_dir=$case_home/root
	mkdir -p "$case_dir/issues/open" "$case_dir/issues/closed" \
		"$case_home/tmp"
	printf '%s\n' 'Unrelated file contents.' > "$case_dir/notes.txt"
	printf '%s\n' 'Existing ticket contents.' \
		> "$case_dir/issues/open/20261113090000_existing.md"
	printf '%s\n' 'Closed ticket contents.' \
		> "$case_dir/issues/closed/20261112090000_closed.md"
	printf '%s\n' '# Open tickets' '' > "$case_dir/ISSUES.md"
	# Preserve legacy index entries, even if their links are stale.
	printf '%s%s\n' '* [202611130900]' \
		'(issues/open/202611130900_existing.md) - Existing' \
		>> "$case_dir/ISSUES.md"
	: > "$case_home/input"
	: > "$case_home/date.log"
	cp -R "$case_dir" "$case_home/expected"
	ok=1
}

check_tmp()
{
	# Ignore the intentional regular-file obstruction case.
	[ -d "$case_home/tmp" ] || return 0
	for temporary in "$case_home/tmp"/* "$case_home/tmp"/.[!.]* \
		"$case_home/tmp"/..?*; do
		if [ -e "$temporary" ] || [ -L "$temporary" ]; then
			printf '  Temporary file was not removed: %s\n' \
				"$temporary" >&2
			ok=0
		fi
	done
}

run_issue()
{
	status=0
	(
		cd "$case_dir" || exit 1
		PATH=$work/bin:$original_path
		ISSUE_DATE_LOG=$case_home/date.log
		TMPDIR=$case_home/tmp
		TZ=Pacific/Honolulu
		export PATH ISSUE_DATE_LOG TMPDIR TZ
		unset EDITOR
		"$issue_shell" "$program" "$@"
	) < "$case_home/input" > "$case_home/stdout" \
		2> "$case_home/stderr" || status=$?
	if [ "$status" -ne 0 ]; then
		printf '  Expected status 0; got %s.\n' "$status" >&2
		cat "$case_home/stderr" >&2
		ok=0
	fi
	check_tmp
}

check_tree()
{
	# Recursive diff options are not specified by POSIX.  Compare entry
	# names and types first, then compare expected files byte for byte.
	for tree in expected root; do
		(
			cd "$case_home/$tree" || exit 1
			find . -type d -print | sort
			printf '%s\n' '-- Regular files --'
			find . -type f -print | sort
			printf '%s\n' '-- Other entries --'
			find . ! -type d ! -type f -print | sort
		) > "$case_home/$tree.paths"
	done
	if ! cmp "$case_home/expected.paths" "$case_home/root.paths" >&2; then
		printf '%s\n' '  Unexpected ticket-root changes.' >&2
		ok=0
	fi
	if ! (
		cd "$case_home/expected" || exit 1
		# Expected fixture names contain no newlines.
		find . -type f -print | while IFS= read -r path; do
			cmp "$path" "$case_dir/$path" || exit 1
		done
	) >&2; then
		printf '%s\n' '  Unexpected ticket-root file contents.' >&2
		ok=0
	fi
	check_tmp
}

finish_case()
{
	if [ "$ok" -eq 1 ]; then
		printf 'ok %s - %s\n' "$count" "$name"
	else
		printf 'not ok %s - %s\n' "$count" "$name"
		failed=$((failed + 1))
	fi
}

for option in help -h -H --help; do
	new_case "$option prints help without mutations"
	run_issue "$option"
	if [ ! -s "$case_home/stdout" ]; then
		printf '%s\n' '  Expected help on standard output.' >&2
		ok=0
	fi
	if [ -s "$case_home/stderr" ]; then
		printf '%s\n' '  Expected empty standard error.' >&2
		ok=0
	fi
	if [ -s "$case_home/date.log" ]; then
		printf '%s\n' '  Help unexpectedly invoked date.' >&2
		ok=0
	fi
	check_tree
	finish_case
done

new_case 'Prompted add preserves details and appends the index entry'
printf '%s\n' 'Preserve prompted input' \
	'First detail line with a literal \backslash.' '' \
	'## Further details' '  Indented detail with trailing spaces.  ' \
	> "$case_home/input"
cat > "$case_home/expected/issues/open/20261114132800_basic-ticket_1.md" \
	<<'EOF'
---
id: 20261114132800
subject: basic-ticket_1
status: open
---

# Preserve prompted input

First detail line with a literal \backslash.

## Further details
EOF
printf '%s\n' '  Indented detail with trailing spaces.  ' \
	>> "$case_home/expected/issues/open/20261114132800_basic-ticket_1.md"
printf '%s%s%s\n' '* [20261114132800]' \
	'(issues/open/20261114132800_basic-ticket_1.md)' \
	' - Preserve prompted input' \
	>> "$case_home/expected/ISSUES.md"
printf '%s\n' 'UTC +%Y%m%d%H%M%S' > "$case_home/expected-date"
run_issue add basic-ticket_1
if ! cmp "$case_home/expected-date" "$case_home/date.log" >&2; then
	printf '%s\n' '  Expected one UTC timestamp request.' >&2
	ok=0
fi
check_tree
finish_case

# The next slice shares the original fixtures but permits expected errors.
run_expect()
{
	expected_status=$1
	shift
	status=0
	(
		cd "$case_dir" || exit 1
		PATH=$case_home/bin:$work/bin:$original_path
		ISSUE_DATE_LOG=$case_home/date.log
		ISSUE_DATE_VALUE=$case_home/date.value
		TMPDIR=$case_home/tmp
		if [ "${without_tmpdir:-0}" -eq 1 ]; then
			unset TMPDIR
		fi
		TZ=Pacific/Honolulu
		LC_ALL=${issue_locale:-C}
		export PATH ISSUE_DATE_LOG ISSUE_DATE_VALUE TMPDIR TZ LC_ALL
		unset EDITOR
		# exec preserves the PID used by the interrupt sender below.
		sh -c 'printf "%s\n" "$$" > "$1"; shift; exec "$@"' sh \
			"$case_home/pid" "$issue_shell" "$program" "$@"
	) < "$case_home/input" > "$case_home/stdout" \
		2> "$case_home/stderr" || status=$?
	if [ "$status" -ne "$expected_status" ]; then
		printf '  Expected status %s; got %s.\n' \
			"$expected_status" "$status" >&2
		cat "$case_home/stderr" >&2
		ok=0
	fi
	if [ "$expected_status" -ne 0 ] && [ ! -s "$case_home/stderr" ]; then
		printf '%s\n' '  Expected an error or cancellation message.' \
			>&2
		ok=0
	fi
	check_tmp
}

snapshot()
{
	rm -rf "$case_home/expected"
	cp -R "$case_dir" "$case_home/expected"
}

expect_ticket()
{
	expected_id=$1
	expected_subject=$2
	expected_title=$3
	expected_file=issues/open/${expected_id}_${expected_subject}.md
	{
		printf '%s\n' '---' "id: $expected_id" \
			"subject: $expected_subject" 'status: open' '---' '' \
			"# $expected_title" ''
		cat "$case_home/body"
	} > "$case_home/expected/$expected_file"
	printf '* [%s](%s) - %s\n' "$expected_id" "$expected_file" \
		"$expected_title" >> "$case_home/expected/ISSUES.md"
}

set_date()
{
	mkdir -p "$case_home/bin"
	printf '%s\n' "$1" > "$case_home/date.value"
	cat > "$case_home/bin/date" <<'EOF'
#!/bin/sh
set -eu
printf '%s %s\n' "${TZ-unset}" "$*" >> "$ISSUE_DATE_LOG"
if [ "${TZ-unset}" != UTC ] || [ "$#" -ne 1 ] ||
	[ "$1" != '+%Y%m%d%H%M%S' ]; then
	exit 1
fi
cat "$ISSUE_DATE_VALUE"
EOF
	chmod +x "$case_home/bin/date"
}

check_no_date()
{
	if [ -s "$case_home/date.log" ]; then
		printf '%s\n' '  Rejected input unexpectedly invoked date.' >&2
		ok=0
	fi
}

reject_usage()
{
	new_case "$1"
	shift
	printf '%s\n' 'Must not create a ticket' 'Unconsumed details' \
		> "$case_home/input"
	run_expect 2 "$@"
	check_no_date
	check_tree
	finish_case
}

new_case 'Repeated adds in the same second receive distinct ids'
printf '%s\n' 'First title' > "$case_home/input"
: > "$case_home/body"
expect_ticket 20261114132800 repeated 'First title'
run_expect 0 add repeated
printf '%s\n' 'Second title' > "$case_home/input"
expect_ticket 20261114132801 repeated 'Second title'
run_expect 0 add repeated
check_tree
finish_case

new_case 'An index without a final newline receives a separate entry'
printf '%s' '* Existing ticket without final newline' \
	> "$case_dir/ISSUES.md"
snapshot
printf '\n' >> "$case_home/expected/ISSUES.md"
printf '%s\n' 'Separate index entry' > "$case_home/input"
: > "$case_home/body"
expect_ticket 20261114132800 newline 'Separate index entry'
run_expect 0 add newline
check_tree
finish_case

new_case 'A differently named open ticket reserves its id'
printf '%s\n' 'Reserved open ticket.' \
	> "$case_dir/issues/open/20261114132800_other.md"
snapshot
printf '%s\n' 'Different subject' > "$case_home/input"
: > "$case_home/body"
expect_ticket 20261114132801 fresh 'Different subject'
run_expect 0 add fresh
check_tree
finish_case

new_case 'A closed ticket reserves its id'
printf '%s\n' 'Reserved closed ticket.' \
	> "$case_dir/issues/closed/20261114132800_other.md"
snapshot
printf '%s\n' 'Closed collision' > "$case_home/input"
: > "$case_home/body"
expect_ticket 20261114132801 fresh 'Closed collision'
run_expect 0 add fresh
check_tree
finish_case

new_case 'Multiple open and closed collisions are skipped without overwrites'
for reserved in open/20261114132800_first closed/20261114132801_second \
	open/20261114132802_third closed/20261114132803_fourth; do
	printf 'Reserved ticket %s.\n' "$reserved" \
		> "$case_dir/issues/$reserved.md"
done
snapshot
printf '%s\n' 'Skip every reserved id' > "$case_home/input"
: > "$case_home/body"
expect_ticket 20261114132804 fresh 'Skip every reserved id'
run_expect 0 add fresh
check_tree
finish_case

new_case 'Collision increments the numeric id, not the calendar timestamp'
set_date 20261231235959
printf '%s\n' 'Reserved year-end ticket.' \
	> "$case_dir/issues/closed/20261231235959_year-end.md"
snapshot
printf '%s\n' 'Numeric increment' > "$case_home/input"
: > "$case_home/body"
expect_ticket 20261231235960 numeric 'Numeric increment'
run_expect 0 add numeric
check_tree
finish_case

new_case 'Collision increment retains fourteen digits and leading zeroes'
set_date 00010101000008
printf '%s\n' 'Reserved leading-zero ticket.' \
	> "$case_dir/issues/open/00010101000008_first.md"
printf '%s\n' 'Another reserved leading-zero ticket.' \
	> "$case_dir/issues/closed/00010101000009_second.md"
snapshot
printf '%s\n' 'Leading zeroes' > "$case_home/input"
: > "$case_home/body"
expect_ticket 00010101000010 padded 'Leading zeroes'
run_expect 0 add padded
check_tree
finish_case

for body_kind in empty unterminated; do
	new_case "Details EOF completes a ticket with $body_kind details"
	printf '%s\n' 'EOF details' > "$case_home/input"
	: > "$case_home/body"
	if [ "$body_kind" = unterminated ]; then
		printf '%s' 'Literal \details with trailing spaces.  ' \
			> "$case_home/body"
	fi
	cat "$case_home/body" >> "$case_home/input"
	expect_ticket 20261114132800 eof-details 'EOF details'
	run_expect 0 add eof-details
	check_tree
	finish_case
done

new_case 'A new ticket root gains both directories and an initial index'
rm -rf "$case_dir/issues" "$case_dir/ISSUES.md"
snapshot
mkdir -p "$case_home/expected/issues/open" \
	"$case_home/expected/issues/closed"
printf '%s\n' '# Open tickets' '' > "$case_home/expected/ISSUES.md"
printf '%s\n' 'New root' > "$case_home/input"
: > "$case_home/body"
expect_ticket 20261114132800 new-root 'New root'
run_expect 0 add new-root
check_tree
finish_case

reject_usage 'No verb is a usage error'
reject_usage 'An unknown verb is a usage error' unknown
reject_usage 'Add requires a short subject' add
reject_usage 'Add rejects extra operands' add good extra
reject_usage 'An empty short subject is rejected' add ''
for subject in 'with space' 'with.dot' 'path/name' '../escape' \
	'with:colon' 'with*glob' 'with?glob'; do
	reject_usage "Invalid short subject: $subject" add "$subject"
done
reject_usage 'A newline in the short subject is rejected' add 'caf
tag'
# UTF-8 bytes must be rejected even when the locale is C.
non_ascii=$(printf 'caf\303\251')
reject_usage 'A non-ASCII short subject is rejected' add "$non_ascii"
reject_usage 'An unknown global short option is rejected' -q
reject_usage 'An unknown global long option is rejected' --unknown
reject_usage 'A help abbreviation is rejected' --hel
reject_usage 'A help option with a value is rejected' --help=yes
reject_usage 'Help after add does not bypass operand validation' \
	add good --help
reject_usage 'Short help after add does not bypass operand validation' \
	add good -h
reject_usage 'A global help flag after a verb is not global help' \
	unknown --help

for subject in help -h -H --help ASCII_09-end; do
	new_case "A help-looking or valid ASCII subject is literal: $subject"
	printf '%s\n' 'Literal subject' > "$case_home/input"
	: > "$case_home/body"
	expect_ticket 20261114132800 "$subject" 'Literal subject'
	run_expect 0 add "$subject"
	check_tree
	finish_case
done

for option in -h -H --help; do
	new_case "Global $option exits immediately before invalid operands"
	run_expect 0 "$option" unknown extra
	if [ ! -s "$case_home/stdout" ] || [ -s "$case_home/stderr" ]; then
		printf '%s\n' '  Expected help output without diagnostics.' >&2
		ok=0
	fi
	check_no_date
	check_tree
	finish_case
done

for title_kind in eof empty; do
	new_case "Title $title_kind aborts without ticket or index changes"
	if [ "$title_kind" = empty ]; then
		printf '\nUnused details\n' > "$case_home/input"
	fi
	run_expect 1 add cancelled
	check_no_date
	check_tree
	finish_case
done

new_case 'A whitespace-only prompted title aborts without changes'
printf ' \t  \nUnused details\n' > "$case_home/input"
run_expect 1 add blank-title
check_no_date
check_tree
finish_case

new_case 'Title EOF in a new root does not create directories or index'
rm -rf "$case_dir/issues" "$case_dir/ISSUES.md"
snapshot
run_expect 1 add cancelled
check_no_date
check_tree
finish_case

# The sender runs in the background, not the script under test.  Starting
# that script asynchronously can make it inherit an ignored SIGINT.
for phase in title details; do
	new_case "SIGINT during $phase input cancels without mutations"
	rm "$case_home/input"
	mkfifo "$case_home/input"
	(
		exec 3> "$case_home/input"
		attempt=0
		prompt_bytes=0
		sent_title=0
		while [ "$attempt" -lt 5 ]; do
			current_bytes=0
			if [ -f "$case_home/stderr" ]; then
				current_bytes=$(wc -c < "$case_home/stderr")
			fi
			if [ -s "$case_home/pid" ] &&
				[ "$current_bytes" -gt "$prompt_bytes" ]; then
				if [ "$phase" = details ] &&
					[ "$sent_title" -eq 0 ]; then
					prompt_bytes=$current_bytes
					printf '%s\n' 'Interrupted title' \
						'Partial details' >&3
					sent_title=1
				else
					IFS= read -r target < "$case_home/pid"
					kill -s INT "$target"
					exec 3>&-
					exit 0
				fi
			fi
			attempt=$((attempt + 1))
			sleep 1
		done
		printf '%s\n' 'Did not observe the input prompt.' >&2
		exec 3>&-
		exit 1
	) > "$case_home/sender.stdout" 2> "$case_home/sender.stderr" &
	sender=$!
	run_expect 1 add interrupted
	if ! wait "$sender"; then
		cat "$case_home/sender.stderr" >&2
		ok=0
	fi
	check_no_date
	check_tree
	finish_case
done

new_case 'Failed index publication leaves no orphan ticket'
rm "$case_dir/ISSUES.md"
mkdir "$case_dir/ISSUES.md"
printf '%s\n' 'Index-path sentinel.' > "$case_dir/ISSUES.md/sentinel"
snapshot
printf '%s\n' 'Cannot publish index' 'Ticket must not remain.' \
	> "$case_home/input"
run_expect 1 add index-failure
check_tree
finish_case

new_case 'An obstructed ticket directory fails without index changes'
rm -rf "$case_dir/issues/open"
printf '%s\n' 'Open-path sentinel.' > "$case_dir/issues/open"
snapshot
printf '%s\n' 'Cannot publish ticket' > "$case_home/input"
run_expect 1 add directory-failure
check_tree
finish_case

new_case 'Failure to obtain a timestamp leaves ticket root unchanged'
mkdir "$case_home/bin"
printf '%s\n' '#!/bin/sh' 'exit 1' > "$case_home/bin/date"
chmod +x "$case_home/bin/date"
printf '%s\n' 'No timestamp' > "$case_home/input"
run_expect 1 add date-failure
check_tree
finish_case

new_case 'An unusable temporary directory leaves ticket root unchanged'
rmdir "$case_home/tmp"
printf '%s\n' 'Temporary-path sentinel.' > "$case_home/tmp"
printf '%s\n' 'No temporary storage' > "$case_home/input"
run_expect 1 add temporary-failure
check_no_date
check_tree
finish_case

new_case 'Creation works with fixture and temporary paths containing spaces'
mv "$case_home" "$case_home with spaces"
case_home="$case_home with spaces"
case_dir=$case_home/root
printf '%s\n' 'Spaced path' > "$case_home/input"
: > "$case_home/body"
expect_ticket 20261114132800 spaced-path 'Spaced path'
run_expect 0 add spaced-path
check_tree
finish_case

new_case 'An unset TMPDIR does not require caller configuration'
printf '%s\n' 'Default temporary storage' > "$case_home/input"
: > "$case_home/body"
expect_ticket 20261114132800 default-tmp 'Default temporary storage'
without_tmpdir=1
run_expect 0 add default-tmp
without_tmpdir=0
check_tree
finish_case

new_case 'A UTF-8 locale does not permit non-ASCII short subjects'
locale -a > "$case_home/locales"
if grep -i -e '^C\.UTF-8$' -e '^C\.utf8$' "$case_home/locales" \
	> /dev/null; then
	printf '%s\n' 'Must not create a ticket' > "$case_home/input"
	issue_locale=C.UTF-8
	run_expect 2 add "$non_ascii"
	issue_locale=C
	check_no_date
	check_tree
	finish_case
else
	printf 'ok %s - %s # SKIP C.UTF-8 is not installed\n' "$count" "$name"
fi

# Editor fixtures exercise the real entry point, not a replacement parser.
new_editor_case()
{
	new_case "$1"
	mkdir -p "$case_home/bin"
	printf '%s\n' 'Standard input must remain unread.' > "$case_home/input"
	: > "$case_home/editor.log"
	: > "$case_home/template.log"
	editor_value=$case_home/bin/fixture-editor
	editor_action=save
	cat > "$editor_value" <<'EOF'
#!/bin/sh
set -eu
printf '%s\n' "$#" >> "$ISSUE_EDITOR_LOG"
[ "$#" -eq 1 ] && [ -f "$1" ] || exit 91
printf '%s\n' "$1" >> "$ISSUE_EDITOR_LOG"
# Inspect the initial document independently of the edited fixture.
awk '
NR == 1 { if ($0 != "---") exit 1; next }
!closed && $0 == "---" { closed = 1; next }
!closed && $0 == "id: 20261114132800" { ids++; next }
!closed && $0 == "subject: cli-slug" { subjects++; next }
!closed && $0 == "status: open" { statuses++; next }
closed && !heading && $0 != "" {
	if ($0 !~ /^#([ \t]|$)/) exit 1
	heading = 1
}
END { if (ids != 1 || subjects != 1 || statuses != 1 ||
	!closed || !heading) exit 1 }
' "$1" || exit 92
printf '%s\n' valid >> "$ISSUE_TEMPLATE_LOG"
case $ISSUE_EDITOR_ACTION in
noop) exit 0 ;;
fail) exit 23 ;;
interrupt)
	IFS= read -r parent < "$ISSUE_EDITOR_PID"
	kill -s INT "$parent"
	exit 0
	;;
esac
cat "$ISSUE_EDITOR_CONTENT" > "$1"
EOF
	chmod +x "$editor_value"
	write_edit 20261114132800 cli-slug open 'Edited title'
}

write_edit()
{
	{
		printf '%s\n' '---'
		[ "$1" = __MISSING__ ] || printf 'id: %s\n' "$1"
		[ "$2" = __MISSING__ ] || printf 'subject: %s\n' "$2"
		[ "$3" = __MISSING__ ] || printf 'status: %s\n' "$3"
		[ -z "${editor_extra:-}" ] || printf '%s\n' "$editor_extra"
		printf '%s\n' '---' '' "# $4" ''
		printf '%s\n' 'Literal \details, trailing spaces.  ' '' \
			'## More details'
		printf '%s' 'Last detail has no final newline.  '
	} > "$case_home/edit.md"
}

run_editor()
{
	expected_status=$1
	shift
	status=0
	# A shared open description proves that even rejected editor settings
	# do not consume stdin.  Opening the input afresh would hide reads.
	exec 3< "$case_home/input"
	(
		cd "$case_dir" || exit 1
		PATH=$case_home/bin:$work/bin:$original_path
		TMPDIR=$case_home/tmp
		TZ=Pacific/Honolulu
		ISSUE_DATE_LOG=$case_home/date.log
		ISSUE_EDITOR_LOG=$case_home/editor.log
		ISSUE_TEMPLATE_LOG=$case_home/template.log
		ISSUE_EDITOR_CONTENT=$case_home/edit.md
		ISSUE_EDITOR_ACTION=$editor_action
		ISSUE_EDITOR_PID=$case_home/pid
		export PATH TMPDIR TZ ISSUE_DATE_LOG ISSUE_EDITOR_LOG \
			ISSUE_TEMPLATE_LOG ISSUE_EDITOR_CONTENT \
			ISSUE_EDITOR_ACTION ISSUE_EDITOR_PID
		unset EDITOR
		if [ "${editor_value+x}" = x ]; then
			EDITOR=$editor_value
			export EDITOR
		fi
		sh -c 'printf "%s\n" "$$" > "$1"; shift; exec "$@"' sh \
			"$case_home/pid" "$issue_shell" "$program" "$@"
	) <&3 > "$case_home/stdout" 2> "$case_home/stderr" || status=$?
	cat <&3 > "$case_home/remaining-input"
	exec 3<&-
	if [ "$status" -ne "$expected_status" ]; then
		printf '  Expected editor status %s; got %s.\n' \
			"$expected_status" "$status" >&2
		cat "$case_home/stderr" >&2
		ok=0
	fi
	if [ "$expected_status" -ne 0 ] && [ ! -s "$case_home/stderr" ]; then
		printf '%s\n' '  Expected an editor error diagnostic.' >&2
		ok=0
	fi
	if ! cmp "$case_home/input" "$case_home/remaining-input" >&2; then
		printf '%s\n' '  Editor mode consumed standard input.' >&2
		ok=0
	fi
	if grep -e 'Issue title:' -e 'Issue details' \
		"$case_home/stdout" "$case_home/stderr" > /dev/null; then
		printf '%s\n' '  Editor mode prompted for input.' >&2
		ok=0
	fi
	check_tmp
}

check_editor_called()
{
	# Exactly one invocation, exactly one existing temporary-file argument.
	if [ "$(wc -l < "$case_home/editor.log")" -ne 2 ] ||
		[ "$(wc -l < "$case_home/template.log")" -ne 1 ]; then
		printf '%s\n' '  Expected one call and a valid template.' \
			>&2
		ok=0
	fi
	printf '%s\n' 'UTC +%Y%m%d%H%M%S' > "$case_home/expected-date"
	if ! cmp "$case_home/expected-date" "$case_home/date.log" >&2; then
		printf '%s\n' '  Expected one UTC template timestamp.' \
			>&2
		ok=0
	fi
}

expect_edit()
{
	edited_file=issues/open/${1}_${2}.md
	cp "$case_home/edit.md" "$case_home/expected/$edited_file"
	printf '* [%s](%s) - %s\n' "$1" "$edited_file" "$3" \
		>> "$case_home/expected/ISSUES.md"
}

for editor_flag in -e --editor; do
	new_editor_case "$editor_flag accepts an editor executable on PATH"
	editor_value=fixture-editor
	expect_edit 20261114132800 cli-slug 'Edited title'
	run_editor 0 add "$editor_flag" cli-slug
	check_editor_called
	check_tree
	finish_case
done

new_editor_case 'An unchanged editor template creates a valid ticket'
editor_action=noop
printf '%s\n' '---' 'id: 20261114132800' 'subject: cli-slug' \
	'status: open' '---' '' '# cli-slug' '' > "$case_home/edit.md"
expect_edit 20261114132800 cli-slug cli-slug
run_editor 0 add -e cli-slug
check_editor_called
check_tree
finish_case

new_editor_case 'Editor executable and temporary paths may contain spaces'
mv "$case_home" "$case_home with spaces"
case_home="$case_home with spaces"
case_dir=$case_home/root
mv "$case_home/bin/fixture-editor" "$case_home/bin/editor with spaces"
editor_value=$case_home/bin/editor\ with\ spaces
expect_edit 20261114132800 cli-slug 'Edited title'
run_editor 0 add --editor cli-slug
check_editor_called
check_tree
finish_case

for edited_id in 12345678901234 00000000000008; do
	new_editor_case \
		"Edited id and subject set filename and index: $edited_id"
	write_edit "$edited_id" Renamed_09-subject open 'Changed title'
	expect_edit "$edited_id" Renamed_09-subject 'Changed title'
	run_editor 0 add -e cli-slug
	check_editor_called
	check_tree
	finish_case
done

new_editor_case 'An unchanged edited id may accompany a changed subject'
write_edit 20261114132800 new-subject open 'Same id, new subject'
expect_edit 20261114132800 new-subject 'Same id, new subject'
run_editor 0 add --editor cli-slug
check_editor_called
check_tree
finish_case

new_editor_case 'Edited id collisions increment across open and closed tickets'
printf '%s\n' 'Reserved open id.' \
	> "$case_dir/issues/open/00000000000008_other.md"
printf '%s\n' 'Reserved closed id.' \
	> "$case_dir/issues/closed/00000000000009_different.md"
snapshot
write_edit 00000000000010 edited-subject open 'Edited collision'
expect_edit 00000000000010 edited-subject 'Edited collision'
write_edit 00000000000008 edited-subject open 'Edited collision'
run_editor 0 add -e cli-slug
check_editor_called
check_tree
finish_case

new_editor_case 'An edited id at the fourteen-digit limit cannot increment'
printf '%s\n' 'Reserved maximum id.' \
	> "$case_dir/issues/closed/99999999999999_existing.md"
snapshot
write_edit 99999999999999 overflow-subject open 'No available id'
run_editor 1 add -e cli-slug
check_editor_called
check_tree
finish_case

for invalid_edit in missing-id empty-id short-id long-id non-ASCII-id \
	bad-id duplicate-id missing-subject empty-subject traversal-subject \
	bad-subject non-ASCII-subject duplicate-subject missing-status \
	wrong-status \
	duplicate-status empty-title whitespace-title missing-title \
	malformed-metadata missing-delimiter; do
	new_editor_case "Invalid edited document is rejected: $invalid_edit"
	case $invalid_edit in
	missing-id) write_edit __MISSING__ valid open Title ;;
	empty-id) write_edit '' valid open Title ;;
	short-id) write_edit 1234567890123 valid open Title ;;
	long-id) write_edit 123456789012345 valid open Title ;;
	non-ASCII-id)
		unicode_id=$(printf '1234567890123\357\274\224')
		write_edit "$unicode_id" valid open Title
		;;
	bad-id) write_edit 1234567890123x valid open Title ;;
	duplicate-id|duplicate-subject|duplicate-status)
		case $invalid_edit in
		duplicate-id) editor_extra='id: 20261114132800' ;;
		duplicate-subject) editor_extra='subject: cli-slug' ;;
		duplicate-status) editor_extra='status: open' ;;
		esac
		write_edit 20261114132800 cli-slug open Title
		editor_extra=
		;;
	missing-subject) write_edit 20261114132800 __MISSING__ open Title ;;
	empty-subject) write_edit 20261114132800 '' open Title ;;
	traversal-subject) write_edit 20261114132800 ../escape open Title ;;
	bad-subject) write_edit 20261114132800 'bad slug' open Title ;;
	non-ASCII-subject) write_edit 20261114132800 "$non_ascii" open Title ;;
	missing-status) write_edit 20261114132800 valid __MISSING__ Title ;;
	wrong-status) write_edit 20261114132800 valid closed Title ;;
	empty-title) write_edit 20261114132800 valid open '' ;;
	whitespace-title)
		blank_title=$(printf ' 	  ')
		write_edit 20261114132800 valid open "$blank_title"
		;;
	missing-title)
		printf '%s\n' '---' 'id: 20261114132800' 'subject: valid' \
			'status: open' '---' '' 'No title heading.' \
			> "$case_home/edit.md"
		;;
	malformed-metadata)
		printf '%s\n' '---' 'id 20261114132800' 'subject: valid' \
			'status: open' '---' '' '# Title' \
			> "$case_home/edit.md"
		;;
	missing-delimiter)
		printf '%s\n' '---' 'id: 20261114132800' 'subject: valid' \
			'status: open' '' '# Title' > "$case_home/edit.md"
		;;
	esac
	run_editor 1 add --editor cli-slug
	check_editor_called
	check_tree
	finish_case
done

for editor_action in fail interrupt; do
	new_editor_case "Editor $editor_action cancels without changes"
	# new_editor_case resets the action for normal cases.
	case $name in
	'Editor fail '*) editor_action=fail ;;
	*) editor_action=interrupt ;;
	esac
	run_editor 1 add -e cli-slug
	check_editor_called
	check_tree
	finish_case
done

for bad_editor in unset empty missing non-executable directory arguments \
	shell-code; do
	new_editor_case "Invalid EDITOR fails immediately: $bad_editor"
	# An empty root proves validation does not create ticket directories.
	rm -rf "$case_dir/issues" "$case_dir/ISSUES.md"
	snapshot
	case $bad_editor in
	unset) unset editor_value ;;
	empty) editor_value= ;;
	missing) editor_value=nonexistent-leadnum-fixture-editor ;;
	non-executable) chmod -x "$editor_value" ;;
	directory) editor_value=$case_home/bin ;;
	arguments) editor_value="$editor_value --some-argument" ;;
	shell-code)
		editor_value="$editor_value; touch EDITOR-EVAL-MUST-NOT-RUN"
		;;
	esac
	run_editor 2 add --editor cli-slug
	check_no_date
	if [ -s "$case_home/editor.log" ]; then
		printf '%s\n' '  Invalid EDITOR was unexpectedly invoked.' >&2
		ok=0
	fi
	check_tree
	finish_case
done

# Strip only the fixture bin from PATH before invoking the real utility.
# Faults are synchronous: no sleep or scheduler-dependent signal sender.
publication_stub()
{
	mkdir -p "$case_home/bin"
	{
		cat <<'EOF'
#!/bin/sh
set -eu
PATH=${PATH#*:}
export PATH
: > "${0%/*}/../fault.called"
EOF
		cat
	} > "$case_home/bin/$1"
	chmod +x "$case_home/bin/$1"
}

check_fault()
{
	if [ ! -f "$case_home/fault.called" ]; then
		printf '%s\n' '  Publication fault was not reached.' >&2
		ok=0
	fi
}

new_case 'TERM after ticket linking rolls back before index commit'
publication_stub ln <<'EOF'
ln "$@" || exit 91
IFS= read -r parent < "${0%/*}/../pid"
kill -s TERM "$parent"
EOF
printf '%s\n' 'Cancel before commit' > "$case_home/input"
run_expect 1 add before-commit
check_fault
check_tree
finish_case

new_case 'TERM after successful index rename reports committed success'
publication_stub mv <<'EOF'
mv "$@" || exit 91
IFS= read -r parent < "${0%/*}/../pid"
kill -s TERM "$parent"
EOF
printf '%s\n' 'Committed ticket' > "$case_home/input"
: > "$case_home/body"
expect_ticket 20261114132800 after-commit 'Committed ticket'
run_expect 0 add after-commit
check_fault
check_tree
finish_case

# Empty pre-existing directories are foreign, even without ticket files.
for directories in none parent open closed both; do
	new_case "Failed index rename restores $directories directory fixture"
	rm -rf "$case_dir/issues" "$case_dir/ISSUES.md"
	case $directories in
	parent) mkdir "$case_dir/issues" ;;
	open|closed) mkdir -p "$case_dir/issues/$directories" ;;
	both) mkdir -p "$case_dir/issues/open" "$case_dir/issues/closed" ;;
	esac
	snapshot
	publication_stub mv <<'EOF'
printf '%s\n' 'Injected index rename failure.' >&2
exit 1
EOF
	printf '%s\n' 'Failed publication' > "$case_home/input"
	run_expect 1 add directory-cleanup
	check_fault
	check_tree
	finish_case
done

new_case 'A raced directory symlink cannot become a published ticket'
mkdir "$case_home/foreign"
printf '%s\n' 'Foreign directory sentinel.' > "$case_home/foreign/sentinel"
cp "$case_home/foreign/sentinel" "$case_home/foreign-sentinel"
raced_file=issues/open/20261114132800_directory-race.md
ln -s "$case_home/foreign" "$case_home/expected/$raced_file"
publication_stub ln <<'EOF'
# The last operand remains the destination if publication adds options.
for destination do :; done
ln -s "${0%/*}/../foreign" "$destination" || exit 91
exec ln "$@"
EOF
printf '%s\n' 'Do not index a directory' > "$case_home/input"
run_expect 1 add directory-race
check_fault
check_tree
# Do not demand concurrent-writer isolation or removal of a redirected
# hard link.  Require failure, an unchanged index and foreign-file safety.
if ! cmp "$case_home/foreign-sentinel" \
	"$case_home/foreign/sentinel" >&2; then
	printf '%s\n' '  Publication changed a foreign file.' >&2
	ok=0
fi
finish_case

printf '1..%s\n' "$count"
printf '# %s cases; %s failed.\n' "$count" "$failed"
[ "$failed" -eq 0 ]
