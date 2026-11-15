#!/bin/sh
# See LICENSE.txt for licensing terms.
# Exercise ticket operations through the real script.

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
command -v git > /dev/null 2>&1 || fail 'Git is required for ticket tests.'

# Never reuse an existing directory or write fixtures in the repository.
[ -n "${TMPDIR:-}" ] || fail 'TMPDIR must name a disposable directory.'
umask 077
work=$TMPDIR/leadnum-issue.$$
mkdir "$work" || fail "Cannot create test directory: $work"
trap 'rm -rf "$work"' 0
trap 'exit 1' HUP INT TERM
work=$(CDPATH='' cd -P "$work" && pwd) || exit 1
# Sanitize once, before any fixture Git or program invocation.  Remove
# every inherited Git variable, including config injection and object,
# index, common-directory and worktree routing, not just GIT_DIR.
git_variables=$(env | awk -F= '/^GIT_[A-Za-z0-9_]*=/ { print $1 }')
for git_variable in $git_variables; do
	unset "$git_variable"
done
HOME=$work/home
XDG_CONFIG_HOME=$work/config
GIT_CONFIG_NOSYSTEM=1
GIT_CONFIG_SYSTEM=/dev/null
GIT_CONFIG_GLOBAL=/dev/null
GIT_TEMPLATE_DIR=$work/templates
# A non-Git fixture must not discover a repository above the test root.
GIT_CEILING_DIRECTORIES=$work
GIT_DISCOVERY_ACROSS_FILESYSTEM=0
mkdir "$HOME" "$XDG_CONFIG_HOME" "$GIT_TEMPLATE_DIR" "$work/hooks"
export HOME XDG_CONFIG_HOME GIT_CONFIG_NOSYSTEM GIT_CONFIG_SYSTEM \
	GIT_CONFIG_GLOBAL GIT_TEMPLATE_DIR GIT_CEILING_DIRECTORIES \
	GIT_DISCOVERY_ACROSS_FILESYSTEM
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
	git -C "$case_dir" init -q || fail 'Cannot initialise ticket fixture.'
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
			find . -path ./.git -prune -o -type d -print | sort
			printf '%s\n' '-- Regular files --'
			find . -path ./.git -prune -o -type f -print | sort
			printf '%s\n' '-- Other entries --'
			find . -path ./.git -prune -o ! -type d ! -type f -print | sort
		) > "$case_home/$tree.paths"
	done
	if ! cmp "$case_home/expected.paths" "$case_home/root.paths" >&2; then
		printf '%s\n' '  Unexpected ticket-root changes.' >&2
		ok=0
	fi
	if ! (
		cd "$case_home/expected" || exit 1
		# Expected fixture names contain no newlines.
		find . -path ./.git -prune -o -type f -print |
		while IFS= read -r path; do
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

check_help()
{
	if ! grep -F -e 'issue.sh open [-e|--editor] SHORT_SUBJECT' \
		"$case_home/stdout" > /dev/null; then
		printf '%s\n' '  Help must advertise the open command.' >&2
		ok=0
	fi
	if grep -E -i -e '(^|[^[:alnum:]_])add([^[:alnum:]_]|$)' \
		"$case_home/stdout" > /dev/null; then
		printf '%s\n' '  Help must not advertise the old add command.' \
			>&2
		ok=0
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
	check_help
	check_tree
	finish_case
done

# Give open distinct staged, unstaged and untracked unrelated contents.
# Compare the complete index, not just a staged pathname or status label.
stage_open_fixture()
{
	git -C "$case_dir" add -- ISSUES.md notes.txt issues/open issues/closed ||
		fail 'Cannot stage open fixture.'
	printf '%s\n' 'Unrelated staged notes.' >> "$case_dir/notes.txt"
	printf '%s\n' 'Unrelated staged ticket detail.' \
		>> "$case_dir/issues/open/20261113090000_existing.md"
	git -C "$case_dir" add -- notes.txt \
		issues/open/20261113090000_existing.md ||
		fail 'Cannot stage unrelated fixture changes.'
	printf '%s\n' 'Unrelated unstaged notes.' >> "$case_dir/notes.txt"
	printf '%s\n' 'Unrelated unstaged ticket detail.' \
		>> "$case_dir/issues/open/20261113090000_existing.md"
	printf '%s\n' 'Unrelated untracked contents.' \
		> "$case_dir/untracked.txt"
	printf '%s\n' 'Prior unstaged issue-list note.' >> "$case_dir/ISSUES.md"
	for path in notes.txt issues/open/20261113090000_existing.md \
		untracked.txt ISSUES.md; do
		cp "$case_dir/$path" "$case_home/expected/$path"
	done
	git -C "$case_dir" ls-files --stage | sort > "$case_home/before-git-index"
	cp "$case_dir/.git/index" "$case_home/before-index-bytes"
}

check_open_git_index()
{
	opened_file=$1
	tab=$(printf '\t')
	{
		while IFS= read -r entry; do
			case $entry in
			*"${tab}ISSUES.md") ;;
			*) printf '%s\n' "$entry" ;;
			esac
		done < "$case_home/before-git-index"
		for path in ISSUES.md "$opened_file"; do
			blob=$(git -C "$case_dir" hash-object --no-filters -- \
				"$case_home/expected/$path") || exit 1
			printf '100644 %s 0\t%s\n' "$blob" "$path"
		done
	} | sort > "$case_home/expected-git-index"
	git -C "$case_dir" ls-files --stage | sort > "$case_home/after-git-index"
	if ! cmp "$case_home/expected-git-index" \
		"$case_home/after-git-index" >&2; then
		printf '%s\n' \
			'  Open must stage only the new ticket and updated ISSUES.md.' >&2
		ok=0
	fi
	printf '%s\n' issues/open/20261113090000_existing.md notes.txt \
		> "$case_home/expected-unstaged-paths"
	git -C "$case_dir" diff --name-only > "$case_home/unstaged-paths"
	if ! cmp "$case_home/expected-unstaged-paths" \
		"$case_home/unstaged-paths" >&2; then
		printf '%s\n' \
			'  Only unrelated pre-existing worktree edits may remain unstaged.' >&2
		ok=0
	fi
}

new_case 'Prompted open stages the ticket and list, preserving other changes'
stage_open_fixture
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
run_issue open basic-ticket_1
if ! cmp "$case_home/expected-date" "$case_home/date.log" >&2; then
	printf '%s\n' '  Expected one UTC timestamp request.' >&2
	ok=0
fi
check_open_git_index issues/open/20261114132800_basic-ticket_1.md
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
	# A Git prerequisite refusal need not prescribe an unsettled status.
	if [ "$expected_status" = nonzero ] && [ "$status" -ne 0 ]; then
		expected_status=$status
	fi
	if [ "$status" != "$expected_status" ]; then
		printf '  Expected status %s; got %s.\n' \
			"$expected_status" "$status" >&2
		cat "$case_home/stderr" >&2
		ok=0
	fi
	if [ "$expected_status" != 0 ] && [ ! -s "$case_home/stderr" ]; then
		printf '%s\n' '  Expected an error or cancellation message.' \
			>&2
		ok=0
	fi
	check_tmp
}

snapshot()
{
	rm -rf "$case_home/expected"
	mkdir "$case_home/expected"
	for entry in "$case_dir"/* "$case_dir"/.[!.]* "$case_dir"/..?*; do
		[ "$entry" != "$case_dir/.git" ] || continue
		[ -e "$entry" ] || [ -L "$entry" ] || continue
		cp -R "$entry" "$case_home/expected/"
	done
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

new_case 'Prompted open requires Git and leaves a non-Git root unchanged'
rm -rf "$case_dir/.git"
printf '%s\n' 'Must not create a ticket' 'Unused details' > "$case_home/input"
run_expect nonzero open needs-git
if [ -e "$case_dir/.git" ]; then
	printf '%s\n' '  Rejected open created Git state.' >&2
	ok=0
fi
check_tree
finish_case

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

check_rejected_add()
{
	printf '%s\n' 'issue.sh: ERROR: Expected open, close or help.' \
		> "$case_home/expected-diagnostic"
	if ! cmp "$case_home/expected-diagnostic" "$case_home/stderr" >&2; then
		printf '%s\n' '  Expected an unknown-command diagnostic for add.' \
			>&2
		ok=0
	fi
	if [ -s "$case_home/stdout" ]; then
		printf '%s\n' '  Rejected add produced standard output.' >&2
		ok=0
	fi
	check_no_date
	check_tree
}

for old_form in bare subject; do
	new_case "The old add command is rejected: $old_form"
	printf '%s\n' 'Must not create a ticket' 'Unconsumed details' \
		> "$case_home/input"
	case $old_form in
	bare) run_expect 2 add ;;
	subject) run_expect 2 add old-subject ;;
	esac
	check_rejected_add
	finish_case
done

new_case 'Repeated opens in the same second receive distinct ids'
printf '%s\n' 'First title' > "$case_home/input"
: > "$case_home/body"
expect_ticket 20261114132800 repeated 'First title'
run_expect 0 open repeated
printf '%s\n' 'Second title' > "$case_home/input"
expect_ticket 20261114132801 repeated 'Second title'
run_expect 0 open repeated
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
run_expect 0 open newline
check_tree
finish_case

new_case 'A differently named open ticket reserves its id'
printf '%s\n' 'Reserved open ticket.' \
	> "$case_dir/issues/open/20261114132800_other.md"
snapshot
printf '%s\n' 'Different subject' > "$case_home/input"
: > "$case_home/body"
expect_ticket 20261114132801 fresh 'Different subject'
run_expect 0 open fresh
check_tree
finish_case

new_case 'A closed ticket reserves its id'
printf '%s\n' 'Reserved closed ticket.' \
	> "$case_dir/issues/closed/20261114132800_other.md"
snapshot
printf '%s\n' 'Closed collision' > "$case_home/input"
: > "$case_home/body"
expect_ticket 20261114132801 fresh 'Closed collision'
run_expect 0 open fresh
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
run_expect 0 open fresh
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
run_expect 0 open numeric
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
run_expect 0 open padded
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
	run_expect 0 open eof-details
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
run_expect 0 open new-root
check_tree
finish_case

reject_usage 'No verb is a usage error'
reject_usage 'An unknown verb is a usage error' unknown
reject_usage 'Open requires a short subject' open
reject_usage 'Open rejects extra operands' open good extra
reject_usage 'An empty short subject is rejected' open ''
for subject in 'with space' 'with.dot' 'path/name' '../escape' \
	'with:colon' 'with*glob' 'with?glob'; do
	reject_usage "Invalid short subject: $subject" open "$subject"
done
reject_usage 'A newline in the short subject is rejected' open 'caf
tag'
# UTF-8 bytes must be rejected even when the locale is C.
non_ascii=$(printf 'caf\303\251')
reject_usage 'A non-ASCII short subject is rejected' open "$non_ascii"
reject_usage 'An unknown global short option is rejected' -q
reject_usage 'An unknown global long option is rejected' --unknown
reject_usage 'A help abbreviation is rejected' --hel
reject_usage 'A help option with a value is rejected' --help=yes
reject_usage 'Help after open does not bypass operand validation' \
	open good --help
reject_usage 'Short help after open does not bypass operand validation' \
	open good -h
reject_usage 'A global help flag after a verb is not global help' \
	unknown --help

for subject in help -h -H --help ASCII_09-end; do
	new_case "A help-looking or valid ASCII subject is literal: $subject"
	printf '%s\n' 'Literal subject' > "$case_home/input"
	: > "$case_home/body"
	expect_ticket 20261114132800 "$subject" 'Literal subject'
	run_expect 0 open "$subject"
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
	check_help
	check_no_date
	check_tree
	finish_case
done

for title_kind in eof empty; do
	new_case "Title $title_kind aborts without ticket or index changes"
	if [ "$title_kind" = empty ]; then
		printf '\nUnused details\n' > "$case_home/input"
	fi
	run_expect 1 open cancelled
	check_no_date
	check_tree
	finish_case
done

new_case 'A whitespace-only prompted title aborts without changes'
printf ' \t  \nUnused details\n' > "$case_home/input"
run_expect 1 open blank-title
check_no_date
check_tree
finish_case

new_case 'Title EOF in a new root does not create directories or index'
rm -rf "$case_dir/issues" "$case_dir/ISSUES.md"
snapshot
run_expect 1 open cancelled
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
	run_expect 1 open interrupted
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
run_expect 1 open index-failure
check_tree
finish_case

new_case 'An obstructed ticket directory fails without index changes'
rm -rf "$case_dir/issues/open"
printf '%s\n' 'Open-path sentinel.' > "$case_dir/issues/open"
snapshot
printf '%s\n' 'Cannot publish ticket' > "$case_home/input"
run_expect 1 open directory-failure
check_tree
finish_case

new_case 'Failure to obtain a timestamp leaves ticket root unchanged'
mkdir "$case_home/bin"
printf '%s\n' '#!/bin/sh' 'exit 1' > "$case_home/bin/date"
chmod +x "$case_home/bin/date"
printf '%s\n' 'No timestamp' > "$case_home/input"
run_expect 1 open date-failure
check_tree
finish_case

new_case 'An unusable temporary directory leaves ticket root unchanged'
rmdir "$case_home/tmp"
printf '%s\n' 'Temporary-path sentinel.' > "$case_home/tmp"
printf '%s\n' 'No temporary storage' > "$case_home/input"
run_expect 1 open temporary-failure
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
run_expect 0 open spaced-path
check_tree
finish_case

new_case 'An unset TMPDIR does not require caller configuration'
printf '%s\n' 'Default temporary storage' > "$case_home/input"
: > "$case_home/body"
expect_ticket 20261114132800 default-tmp 'Default temporary storage'
without_tmpdir=1
run_expect 0 open default-tmp
without_tmpdir=0
check_tree
finish_case

new_case 'A UTF-8 locale does not permit non-ASCII short subjects'
locale -a > "$case_home/locales"
if grep -i -e '^C\.UTF-8$' -e '^C\.utf8$' "$case_home/locales" \
	> /dev/null; then
	printf '%s\n' 'Must not create a ticket' > "$case_home/input"
	issue_locale=C.UTF-8
	run_expect 2 open "$non_ascii"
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
	# Safety rejections need not prescribe an otherwise unsettled status.
	if [ "$expected_status" = nonzero ] && [ "$status" -ne 0 ]; then
		expected_status=$status
	fi
	if [ "$status" != "$expected_status" ]; then
		printf '  Expected editor status %s; got %s.\n' \
			"$expected_status" "$status" >&2
		cat "$case_home/stderr" >&2
		ok=0
	fi
	if [ "$expected_status" != 0 ] && [ ! -s "$case_home/stderr" ]; then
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
	new_editor_case \
		"The old add command rejects $editor_flag with a subject"
	run_editor 2 add "$editor_flag" cli-slug
	check_rejected_add
	if [ -s "$case_home/editor.log" ]; then
		printf '%s\n' '  Rejected add unexpectedly invoked the editor.' \
			>&2
		ok=0
	fi
	finish_case
done

for editor_flag in -e --editor; do
	new_editor_case "$editor_flag stages the edited ticket and issue list"
	stage_open_fixture
	editor_value=fixture-editor
	write_edit 12345678901234 edited-slug open 'Edited title'
	expect_edit 12345678901234 edited-slug 'Edited title'
	run_editor 0 open "$editor_flag" cli-slug
	check_editor_called
	check_open_git_index issues/open/12345678901234_edited-slug.md
	check_tree
	finish_case
done

new_editor_case 'Editor open requires Git and leaves a non-Git root unchanged'
rm -rf "$case_dir/.git"
run_editor nonzero open --editor cli-slug
if [ -e "$case_dir/.git" ]; then
	printf '%s\n' '  Rejected editor open created Git state.' >&2
	ok=0
fi
check_tree
finish_case

new_editor_case 'An unchanged editor template creates a valid ticket'
editor_action=noop
printf '%s\n' '---' 'id: 20261114132800' 'subject: cli-slug' \
	'status: open' '---' '' '# cli-slug' '' > "$case_home/edit.md"
expect_edit 20261114132800 cli-slug cli-slug
run_editor 0 open -e cli-slug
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
run_editor 0 open --editor cli-slug
check_editor_called
check_tree
finish_case

for edited_id in 12345678901234 00000000000008; do
	new_editor_case \
		"Edited id and subject set filename and index: $edited_id"
	write_edit "$edited_id" Renamed_09-subject open 'Changed title'
	expect_edit "$edited_id" Renamed_09-subject 'Changed title'
	run_editor 0 open -e cli-slug
	check_editor_called
	check_tree
	finish_case
done

new_editor_case 'An unchanged edited id may accompany a changed subject'
write_edit 20261114132800 new-subject open 'Same id, new subject'
expect_edit 20261114132800 new-subject 'Same id, new subject'
run_editor 0 open --editor cli-slug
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
run_editor 0 open -e cli-slug
check_editor_called
check_tree
finish_case

new_editor_case 'An edited id at the fourteen-digit limit cannot increment'
printf '%s\n' 'Reserved maximum id.' \
	> "$case_dir/issues/closed/99999999999999_existing.md"
snapshot
write_edit 99999999999999 overflow-subject open 'No available id'
run_editor 1 open -e cli-slug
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
	run_editor 1 open --editor cli-slug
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
	run_editor 1 open -e cli-slug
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
	run_editor 2 open --editor cli-slug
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

check_boundary()
{
	if [ ! -f "$case_home/$1.reached" ]; then
		printf '  Transaction boundary was not reached: %s.\n' "$1" >&2
		ok=0
	fi
}

check_prior_git_index()
{
	if [ -f "$case_home/before-index-bytes" ]; then
		if ! cmp "$case_home/before-index-bytes" \
			"$case_dir/.git/index" >&2; then
			printf '%s\n' '  Rollback did not restore the exact prior Git index.' >&2
			ok=0
		fi
	elif [ -e "$case_dir/.git/index" ]; then
		printf '%s\n' '  Rollback created a previously absent Git index.' >&2
		ok=0
	fi
	if [ -e "$case_dir/.git/index.lock" ]; then
		printf '%s\n' '  Transaction left a Git index lock behind.' >&2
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
run_expect 1 open before-commit
check_fault
check_tree
finish_case

new_case 'TERM after issue-list rename rolls back before Git index publication'
stage_open_fixture
publication_stub mv <<'EOF'
for destination do :; done
case $destination in
ISSUES.md|*/ISSUES.md) ;;
*) exec mv "$@" ;;
esac
[ ! -f "${0%/*}/../list-signal.reached" ] || exec mv "$@"
mv "$@" || exit 91
: > "${0%/*}/../list-signal.reached"
IFS= read -r parent < "${0%/*}/../pid"
kill -s TERM "$parent"
EOF
printf '%s\n' 'Cancelled before Git publication' > "$case_home/input"
run_expect 1 open before-git-commit
check_fault
check_boundary list-signal
check_prior_git_index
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
for destination do :; done
case $destination in
ISSUES.md|*/ISSUES.md) ;;
*) exec mv "$@" ;;
esac
: > "${0%/*}/../list-failure.reached"
printf '%s\n' 'Injected index rename failure.' >&2
exit 1
EOF
	printf '%s\n' 'Failed publication' > "$case_home/input"
	run_expect 1 open directory-cleanup
	check_fault
	check_boundary list-failure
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
run_expect 1 open directory-race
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

# Git fixtures use only disposable repositories, never the real index.
stage_close_fixture()
{
	git -C "$case_dir" init -q || fail 'Cannot initialise close fixture.'
	git -C "$case_dir" add -- ISSUES.md notes.txt issues/open issues/closed ||
		fail 'Cannot stage close fixture.'
	printf '%s\n' 'Unrelated staged notes.' >> "$case_dir/notes.txt"
	git -C "$case_dir" add -- notes.txt || fail 'Cannot stage notes.'
	printf '%s\n' 'Unrelated unstaged notes.' >> "$case_dir/notes.txt"
	git -C "$case_dir" ls-files --stage | sort > "$case_home/before-git-index"
	cp "$case_home/before-git-index" "$case_home/expected-git-index"
	git -C "$case_dir" show ":issues/open/$ticket_name" \
		> "$case_home/staged-ticket"
	publication_stub git <<'EOF'
[ "${1-}" = mv ] || exec git "$@"
printf '%s\n' "$@" >> "${0%/*}/../git-move.log"
for destination do :; done
git "$@" || exit "$?"
case $destination in
issues/closed/20261114162351_close-slice.md)
	: > "${0%/*}/../git-move-forward.reached"
	;;
esac
EOF
}

check_close_git_index()
{
	git -C "$case_dir" ls-files --stage | sort > "$case_home/after-git-index"
	if ! cmp "$case_home/expected-git-index" \
		"$case_home/after-git-index" >&2; then
		printf '%s\n' '  Close changed unexpected Git index entries.' >&2
		ok=0
	fi
}

expect_close_git_rename()
{
	tab=$(printf '	')
	{
		while IFS= read -r entry; do
			case $entry in
			*"${tab}ISSUES.md") ;;
			*"${tab}issues/open/$ticket_name")
				printf '%s	%s\n' "${entry%%"$tab"*}" \
					"issues/closed/$ticket_name"
				;;
			*) printf '%s\n' "$entry" ;;
			esac
		done < "$case_home/before-git-index"
		blob=$(git -C "$case_dir" hash-object --no-filters -- \
			"$case_home/expected/ISSUES.md") || exit 1
		printf '100644 %s 0	ISSUES.md\n' "$blob"
	} | sort > "$case_home/expected-git-index"
}

new_editor_case 'Git close stages the rename and list, preserving other changes'
ticket_name=20261114162351_close-slice.md
printf '%s\n' '' '# Close this ticket' '' \
	'Literal \details with trailing spaces.  ' '' 'status: open' \
	> "$case_home/body"
printf '%s' 'Last detail has no final newline.  ' >> "$case_home/body"
{
	printf '%s\n' '---' 'id: 20261114162351' 'subject: close-slice' \
		'status: open' '---'
	cat "$case_home/body"
} > "$case_dir/issues/open/$ticket_name"
{
	printf '%s\n' '---' 'id: 20261114162351' 'subject: close-slice' \
		'status: closed' '---'
	cat "$case_home/body"
} > "$case_home/expected/issues/closed/$ticket_name"
printf '* [%s](issues/open/%s) - %s\n' 20261114162351 "$ticket_name" \
	'Close this ticket' >> "$case_dir/ISSUES.md"
# The legacy bullet before the target and another bullet after it survive.
for tree in root expected; do
	printf '%s%s\n' '* [20261115120000]' \
		'(issues/open/20261115120000_other.md) - Other ticket' \
		>> "$case_home/$tree/ISSUES.md"
	printf '%s\n' '---' 'id: 20261115120000' 'subject: other' \
		'status: open' '---' '' '# Other ticket' \
		> "$case_home/$tree/issues/open/20261115120000_other.md"
done
stage_close_fixture
# Include a dirty prior list edit in the newly staged issue list.
for tree in root expected; do
	printf '%s\n' 'Prior unstaged issue-list note.' \
		>> "$case_home/$tree/ISSUES.md"
done
# The worktree body differs from the staged source blob before closing.
printf '\nUnstaged ticket detail.  ' >> "$case_dir/issues/open/$ticket_name"
printf '\nUnstaged ticket detail.  ' \
	>> "$case_home/expected/issues/closed/$ticket_name"
cp "$case_dir/notes.txt" "$case_home/expected/notes.txt"
expect_close_git_rename
publication_stub git <<'EOF'
if [ "${1-}" = mv ]; then
	printf '%s\n' "$@" >> "${0%/*}/../git-move.log"
fi
exec git "$@"
EOF
run_editor 0 close 20261114162351
printf '%s\n' mv -- "issues/open/$ticket_name" \
	"issues/closed/$ticket_name" > "$case_home/expected-git-move"
if ! cmp "$case_home/expected-git-move" "$case_home/git-move.log" >&2; then
	printf '%s\n' '  Close did not delegate the forward git mv.' >&2
	ok=0
fi
check_close_git_index
if ! git -C "$case_dir" show ":issues/closed/$ticket_name" \
	> "$case_home/closed-index-ticket" ||
	! cmp "$case_home/staged-ticket" "$case_home/closed-index-ticket" >&2; then
	printf '%s\n' '  Closed index blob is not the original staged ticket.' >&2
	ok=0
fi
printf '%s\n' "issues/closed/$ticket_name" notes.txt \
	> "$case_home/expected-unstaged-paths"
git -C "$case_dir" diff --name-only > "$case_home/unstaged-paths"
if ! cmp "$case_home/expected-unstaged-paths" \
	"$case_home/unstaged-paths" >&2; then
	printf '%s\n' '  Only ticket metadata, dirty details and notes stay unstaged.' >&2
	ok=0
fi
if [ -s "$case_home/date.log" ]; then
	printf '%s\n' '  Close unexpectedly invoked date.' >&2
	ok=0
fi
if [ -s "$case_home/editor.log" ]; then
	printf '%s\n' '  Close unexpectedly invoked the editor.' >&2
	ok=0
fi
check_tree
finish_case

# Close fixtures keep byte-for-byte expectations outside the ticket root.
new_close_case()
{
	new_editor_case "$1"
	ticket_name=20261114162351_close-slice.md
	printf '%s\n' '' '# Close this ticket' '' \
		'Literal \details with trailing spaces.  ' '' 'status: open' \
		> "$case_home/body"
	printf '%s' 'Last detail has no final newline.  ' >> "$case_home/body"
	{
		printf '%s\n' '---' 'id: 20261114162351' 'subject: close-slice' \
			'status: open' '---'
		cat "$case_home/body"
	} > "$case_dir/issues/open/$ticket_name"
	{
		printf '%s\n' '---' 'id: 20261114162351' 'subject: close-slice' \
			'status: closed' '---'
		cat "$case_home/body"
	} > "$case_home/closed-ticket"
	cp "$case_dir/ISSUES.md" "$case_home/closed-index"
	printf '* [%s](issues/open/%s) - %s\n' 20261114162351 \
		"$ticket_name" 'Close this ticket' >> "$case_dir/ISSUES.md"
	# Neither ID mentions nor an unterminated tail are ticket entries.
	for index in "$case_dir/ISSUES.md" "$case_home/closed-index"; do
		printf '%s\n' 'Prose about 20261114162351 must survive.' \
			'* A related note mentions 20261114162351.' \
			'* [20261115120000](issues/open/other.md) - See 20261114162351' \
			>> "$index"
		printf '%s' 'Unterminated \index tail mentioning 20261114162351.  ' \
			>> "$index"
	done
	# Distinguish staged source text from later worktree-only details.
	printf '\nStaged ticket detail.  ' >> "$case_dir/issues/open/$ticket_name"
	printf '\nStaged ticket detail.  ' >> "$case_home/closed-ticket"
	stage_close_fixture
	printf '\nUnstaged ticket detail.  ' \
		>> "$case_dir/issues/open/$ticket_name"
	printf '\nUnstaged ticket detail.  ' >> "$case_home/closed-ticket"
	# Preserve an independently unstaged edit to the human issue list too.
	for index in "$case_dir/ISSUES.md" "$case_home/closed-index"; do
		printf '\nUnstaged issue-list note.  ' >> "$index"
	done
	snapshot
	cp "$case_dir/.git/index" "$case_home/before-index-bytes"
}

expect_close()
{
	rm "$case_home/expected/issues/open/$ticket_name"
	cp "$case_home/closed-ticket" \
		"$case_home/expected/issues/closed/$ticket_name"
	cp "$case_home/closed-index" "$case_home/expected/ISSUES.md"
	expect_close_git_rename
}

check_close_idle()
{
	check_no_date
	check_close_git_index
	if [ -s "$case_home/editor.log" ]; then
		printf '%s\n' '  Close unexpectedly invoked the editor.' >&2
		ok=0
	fi
}

new_close_case \
	'A committed baseline reports a staged rename and preserves dirty layers'
# Commit only the disposable index, with command-local identity and no
# signing or hooks.  Then make ticket, list and notes differ in HEAD,
# index and worktree, rather than comparing staged additions alone.
git -C "$case_dir" -c user.name=Fixture \
	-c user.email=fixture@example.invalid -c commit.gpgsign=false \
	-c core.hooksPath="$work/hooks" commit -q -m 'Disposable baseline' ||
	fail 'Cannot commit disposable baseline.'
git -C "$case_dir" rev-parse HEAD > "$case_home/before-head"
chmod +x "$case_dir/issues/open/$ticket_name"
git -C "$case_dir" add -- "issues/open/$ticket_name" ISSUES.md notes.txt ||
	fail 'Cannot stage distinct fixture changes.'
git -C "$case_dir" show ":issues/open/$ticket_name" \
	> "$case_home/staged-ticket"
git -C "$case_dir" ls-files --stage | sort > "$case_home/before-git-index"
printf '\nFurther unstaged ticket detail.  ' \
	>> "$case_dir/issues/open/$ticket_name"
printf '\nFurther unstaged ticket detail.  ' >> "$case_home/closed-ticket"
for index in "$case_dir/ISSUES.md" "$case_home/closed-index"; do
	printf '\nFurther unstaged issue-list note.  ' >> "$index"
done
printf '%s\n' 'Further unstaged notes.' >> "$case_dir/notes.txt"
snapshot
expect_close
run_editor 0 close 20261114162351
check_close_idle
check_tree
git -C "$case_dir" diff --cached --name-status --find-renames=50% \
	> "$case_home/staged-diff"
if ! awk -F '	' -v old="issues/open/$ticket_name" \
	-v new="issues/closed/$ticket_name" '
$1 == "M" && $2 == "ISSUES.md" { lists++; next }
$1 == "M" && $2 == "notes.txt" { notes++; next }
$1 ~ /^R[0-9]+$/ && $2 == old && $3 == new { renames++; next }
{ bad++ }
END { if (lists != 1 || notes != 1 || renames != 1 || bad) exit 1 }
' "$case_home/staged-diff"; then
	printf '%s\n' '  Expected a staged rename, list edit and notes edit.' >&2
	cat "$case_home/staged-diff" >&2
	ok=0
fi
if ! git -C "$case_dir" show ":issues/closed/$ticket_name" \
	> "$case_home/closed-index-ticket" ||
	! cmp "$case_home/staged-ticket" "$case_home/closed-index-ticket" >&2; then
	printf '%s\n' '  Close replaced the separately staged ticket blob.' >&2
	ok=0
fi
printf '%s\n' "issues/closed/$ticket_name" notes.txt \
	> "$case_home/expected-unstaged-paths"
git -C "$case_dir" diff --name-only > "$case_home/unstaged-paths"
if ! cmp "$case_home/expected-unstaged-paths" \
	"$case_home/unstaged-paths" >&2; then
	printf '%s\n' '  Only dirty ticket contents and notes may remain unstaged.' >&2
	ok=0
fi
git -C "$case_dir" rev-parse HEAD > "$case_home/after-head"
if ! cmp "$case_home/before-head" "$case_home/after-head" >&2; then
	printf '%s\n' '  Close changed the disposable baseline commit.' >&2
	ok=0
fi
finish_case

new_close_case 'Close rejects a valid untracked ticket without changes'
git -C "$case_dir" rm -q -f --cached -- "issues/open/$ticket_name" ||
	fail 'Cannot untrack disposable ticket.'
git -C "$case_dir" ls-files --stage | sort > "$case_home/expected-git-index"
run_editor nonzero close 20261114162351
check_close_idle
check_tree
finish_case

new_close_case 'Close rejects a valid ticket root outside Git without changes'
rm -rf "$case_dir/.git"
run_editor nonzero close 20261114162351
check_no_date
if [ -e "$case_dir/.git" ] || [ -s "$case_home/editor.log" ]; then
	printf '%s\n' '  Rejected close created Git state or invoked the editor.' >&2
	ok=0
fi
check_tree
finish_case

new_close_case 'Replacing the VCS transaction functions permits another backend'
for function in require begin stage publish rollback release; do
	printf 'vcs_%s()\n{\n\treturn 0\n}\n' "$function" \
		> "$case_home/vcs_$function.function"
done
cat > "$case_home/vcs_move.function" <<'EOF'
vcs_move()
{
	printf '%s\n' "$@" >> "${0%/*}/replacement.log"
	mv "$1" "$2"
}
EOF
# Replace the complete backend in a disposable script copy.  Reject a
# missing or duplicated function instead of accidentally testing the
# original backend; leave the production source untouched.
awk -v directory="$case_home" '
/^vcs_(require|begin|stage|publish|rollback|release|move)\(\)$/ {
	function_name = $0
	sub(/\(\)$/, "", function_name)
	if (seen[function_name]++) exit 1
	count++
	replacement = directory "/" function_name ".function"
	while ((getline line < replacement) > 0) print line
	close(replacement)
	skipping = 1
	next
}
skipping && $0 == "}" { skipping = 0; next }
!skipping { print }
END { if (count != 7 || skipping) exit 1 }
' "$program" > "$case_home/replaced-issue.sh" ||
	fail 'Cannot replace the disposable VCS backend.'
publication_stub git <<'EOF'
: > "${0%/*}/../git-forbidden.called"
printf '%s\n' 'Git must stay inside the replaceable backend.' >&2
exit 97
EOF
expect_close
cp "$case_home/before-git-index" "$case_home/expected-git-index"
original_program=$program
program=$case_home/replaced-issue.sh
run_editor 0 close 20261114162351
program=$original_program
printf '%s\n' "issues/open/$ticket_name" "issues/closed/$ticket_name" \
	> "$case_home/expected-replacement"
if ! cmp "$case_home/expected-replacement" "$case_home/replacement.log" >&2 ||
	[ -e "$case_home/git-forbidden.called" ]; then
	printf '%s\n' '  Close escaped the replaced VCS boundary.' >&2
	ok=0
fi
check_close_idle
check_tree
finish_case

new_close_case 'Close preserves an indexed destination absent from the worktree'
printf '%s\n' 'Foreign indexed destination.' \
	> "$case_dir/issues/closed/$ticket_name"
git -C "$case_dir" add -- "issues/closed/$ticket_name" ||
	fail 'Cannot stage disposable destination.'
rm "$case_dir/issues/closed/$ticket_name"
git -C "$case_dir" ls-files --stage | sort > "$case_home/expected-git-index"
run_editor nonzero close 20261114162351
check_close_idle
check_tree
finish_case

for path_kind in relative dot-relative absolute; do
	new_close_case "Close accepts $path_kind paths in a root with spaces"
	mv "$case_home" "$case_home with spaces"
	case_home="$case_home with spaces"
	case_dir=$case_home/root
	case $path_kind in
	relative) ticket_path=issues/open/$ticket_name ;;
	dot-relative) ticket_path=./issues/open/../open/$ticket_name ;;
	absolute) ticket_path=$case_dir/issues/open/$ticket_name ;;
	esac
	expect_close
	run_editor 0 close "$ticket_path"
	check_close_idle
	check_tree
	finish_case
done

for missing_kind in id relative absolute foreign-id foreign-relative \
	foreign-absolute root-local outside-relative outside-absolute; do
	new_close_case "Close rejects a missing or nonproject ticket: $missing_kind"
	foreign_name=20261116123456_foreign.md
	mkdir -p "$case_dir/other-project/issues/open"
	printf '%s\n' '---' 'id: 20261116123456' 'subject: foreign' \
		'status: open' '---' '' '# Foreign ticket' \
		> "$case_dir/other-project/issues/open/$foreign_name"
	printf '%s\n' '* Foreign project index.' \
		> "$case_dir/other-project/ISSUES.md"
	cp "$case_dir/issues/open/$ticket_name" "$case_dir/$ticket_name"
	cp "$case_dir/other-project/issues/open/$foreign_name" \
		"$case_home/$foreign_name"
	cp "$case_home/$foreign_name" "$case_home/foreign-expected"
	snapshot
	case $missing_kind in
	id) ticket_path=20991231235959 ;;
	relative) ticket_path=issues/open/20991231235959_missing.md ;;
	absolute) ticket_path=$case_dir/issues/open/20991231235959_missing.md ;;
	foreign-id) ticket_path=20261116123456 ;;
	foreign-relative) ticket_path=other-project/issues/open/$foreign_name ;;
	foreign-absolute)
		ticket_path=$case_dir/other-project/issues/open/$foreign_name
		;;
	root-local) ticket_path=./$ticket_name ;;
	outside-relative) ticket_path=../$foreign_name ;;
	outside-absolute) ticket_path=$case_home/$foreign_name ;;
	esac
	run_editor 2 close "$ticket_path"
	check_close_idle
	check_tree
	if ! cmp "$case_home/foreign-expected" \
		"$case_home/$foreign_name" >&2; then
		printf '%s\n' '  Close changed a ticket outside the project.' >&2
		ok=0
	fi
	finish_case
done

new_close_case \
	'Close by id preserves ID mentions and an unterminated index tail'
expect_close
run_editor 0 close 20261114162351
check_close_idle
check_tree
finish_case

for closed_directory in existing absent; do
	new_close_case \
		"Failed close index rename restores closed directory: $closed_directory"
	if [ "$closed_directory" = absent ]; then
		rm -rf "$case_dir/issues/closed"
		snapshot
	fi
	publication_stub mv <<'EOF'
for destination do :; done
case $destination in
ISSUES.md|*/ISSUES.md) ;;
*) exec mv "$@" ;;
esac
# Only the real index-publication attempt triggers this fault.
: > "${0%/*}/../index-failure.reached"
printf '%s\n' 'Injected close index rename failure.' >&2
exit 1
EOF
	run_editor 1 close 20261114162351
	check_fault
	if [ ! -f "$case_home/index-failure.reached" ]; then
		printf '%s\n' '  Close index publication failure was not injected.' >&2
		ok=0
	fi
	if [ ! -f "$case_home/git-move-forward.reached" ]; then
		printf '%s\n' '  Index failure did not follow a real forward git mv.' >&2
		ok=0
	fi
	check_prior_git_index
	check_close_idle
	check_tree
	finish_case
done

for obstruction in file directory; do
	new_close_case \
		"Close preserves an obstructing closed destination: $obstruction"
	case $obstruction in
	file)
		printf '%s\n' 'Foreign destination contents.' \
			> "$case_dir/issues/closed/$ticket_name"
		;;
	directory)
		mkdir "$case_dir/issues/closed/$ticket_name"
		printf '%s\n' 'Foreign directory sentinel.' \
			> "$case_dir/issues/closed/$ticket_name/sentinel"
		;;
	esac
	snapshot
	run_editor nonzero close 20261114162351
	check_close_idle
	check_tree
	finish_case
done

new_close_case 'Failed git mv preserves the original index and dirty worktree'
publication_stub git <<'EOF'
[ "${1-}" = mv ] || exec git "$@"
for destination do :; done
case $destination in
issues/closed/20261114162351_close-slice.md)
	: > "${0%/*}/../git-move-failure.reached"
	printf '%s\n' 'Injected git mv failure.' >&2
	exit 1
	;;
esac
exec git "$@"
EOF
run_editor 1 close 20261114162351
check_fault
if [ ! -f "$case_home/git-move-failure.reached" ]; then
	printf '%s\n' '  Forward Git move failure was not injected.' >&2
	ok=0
fi
check_prior_git_index
check_close_idle
check_tree
finish_case

# Signal the real VCS move after it has changed both worktree and index.
new_close_case \
	'TERM after git mv restores staged and unstaged open-ticket contents'
publication_stub git <<'EOF'
[ "${1-}" = mv ] || exec git "$@"
for destination do :; done
git "$@" || exit 91
case $destination in
issues/closed/20261114162351_close-slice.md)
	: > "${0%/*}/../git-move-signal.reached"
	IFS= read -r parent < "${0%/*}/../pid"
	kill -s TERM "$parent"
	;;
esac
EOF
run_editor 1 close 20261114162351
check_fault
if [ ! -f "$case_home/git-move-signal.reached" ]; then
	printf '%s\n' '  Git move signal boundary was not reached.' >&2
	ok=0
fi
check_prior_git_index
check_close_idle
check_tree
finish_case

new_close_case \
	'TERM after close list rename rolls back before Git index publication'
publication_stub mv <<'EOF'
for destination do :; done
case $destination in
ISSUES.md|*/ISSUES.md) ;;
*) exec mv "$@" ;;
esac
[ ! -f "${0%/*}/../list-signal.reached" ] || exec mv "$@"
mv "$@" || exit 91
: > "${0%/*}/../list-signal.reached"
IFS= read -r parent < "${0%/*}/../pid"
kill -s TERM "$parent"
EOF
run_editor 1 close 20261114162351
check_fault
check_boundary list-signal
check_prior_git_index
check_close_idle
check_tree
finish_case

# Fail only after the real add has changed its active index.  A failed
# command is not evidence that staging had no effects.  Open stages one
# of its two operands; close stages the updated list before returning 1.
partial_add_stub()
{
	publication_stub git <<'EOF'
[ "${1-}" = add ] || exec git "$@"
shift
[ "${1-}" != -- ] || shift
[ "$#" -ge 1 ] || exit 92
git ls-files --stage > "${0%/*}/../partial-before"
git add -- "$1" || exit 91
git ls-files --stage > "${0%/*}/../partial-after"
if cmp -s "${0%/*}/../partial-before" "${0%/*}/../partial-after"; then
	printf '%s\n' 'Injected add did not change the active Git index.' >&2
	exit 93
fi
: > "${0%/*}/../partial-add.reached"
printf '%s\n' 'Injected failure after partial Git staging.' >&2
exit 1
EOF
}

# Match only the final Git index, not ISSUES.md or the closed-ticket
# content swap.  Inject once so a genuine rollback can publish its backup.
git_publication_stub()
{
	printf '%s\n' "$1" > "$case_home/publication-action"
	publication_stub mv <<'EOF'
for destination do :; done
case $destination in
.git/index|*/.git/index) ;;
*) exec mv "$@" ;;
esac
[ ! -f "${0%/*}/../git-publication.reached" ] || exec mv "$@"
IFS= read -r action < "${0%/*}/../publication-action"
case $action in
before)
	: > "${0%/*}/../git-publication.reached"
	printf '%s\n' 'Injected failure before final Git index rename.' >&2
	exit 1
	;;
after)
	mv "$@" || exit 91
	: > "${0%/*}/../git-publication.reached"
	printf '%s\n' 'Injected failure after final Git index rename.' >&2
	exit 1
	;;
signal)
	mv "$@" || exit 91
	: > "${0%/*}/../git-publication.reached"
	IFS= read -r parent < "${0%/*}/../pid"
	kill -s TERM "$parent"
	;;
*) exit 92 ;;
esac
EOF
}

for operation in open close; do
	for fault in partial-add index-before index-after stage-signal index-signal; do
		case $operation in
		open)
			new_case "Open transaction preserves dirty layers: $fault"
			stage_open_fixture
			printf '%s\n' 'Transactional ticket' > "$case_home/input"
			: > "$case_home/body"
			;;
		close)
			new_close_case "Close transaction preserves dirty layers: $fault"
			;;
		esac
		case $fault in
		partial-add) partial_add_stub ;;
		index-before) git_publication_stub before ;;
		index-after) git_publication_stub after ;;
		index-signal) git_publication_stub signal ;;
		stage-signal)
			publication_stub git <<'EOF'
[ "${1-}" = add ] || exec git "$@"
git "$@" || exit 91
: > "${0%/*}/../stage-signal.reached"
IFS= read -r parent < "${0%/*}/../pid"
kill -s TERM "$parent"
EOF
			;;
		esac
		expected_result=1
		if [ "$fault" = index-signal ]; then
			expected_result=0
			case $operation in
			open) expect_ticket 20261114132800 transaction 'Transactional ticket' ;;
			close) expect_close ;;
			esac
		fi
		case $operation in
		open) run_expect "$expected_result" open transaction ;;
		close) run_editor "$expected_result" close 20261114162351 ;;
		esac
		check_fault
		case $fault in
		partial-add|stage-signal) check_boundary "$fault" ;;
		*) check_boundary git-publication ;;
		esac
		if [ "$expected_result" -eq 0 ]; then
			case $operation in
			open) check_open_git_index issues/open/20261114132800_transaction.md ;;
			close) check_close_idle ;;
			esac
		else
			check_prior_git_index
			case $operation in
			close) check_close_idle ;;
			esac
		fi
		check_tree
		finish_case
	done
done

# No pre-existing list, ticket directories or Git index may be fabricated
# by rollback.  This complements the dirty, fully populated fixtures.
for fault in partial-add index-before index-after; do
	new_case "Failed open restores an empty root and absent Git index: $fault"
	rm -rf "$case_dir/issues" "$case_dir/ISSUES.md"
	snapshot
	case $fault in
	partial-add) partial_add_stub ;;
	index-before) git_publication_stub before ;;
	index-after) git_publication_stub after ;;
	esac
	printf '%s\n' 'Do not leave new state' > "$case_home/input"
	run_expect 1 open empty-transaction
	check_fault
	case $fault in
	partial-add) check_boundary partial-add ;;
	*) check_boundary git-publication ;;
	esac
	check_prior_git_index
	check_tree
	finish_case
done

printf '1..%s\n' "$count"
printf '# %s cases; %s failed.\n' "$count" "$failed"
[ "$failed" -eq 0 ]
