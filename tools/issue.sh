#!/bin/sh
# See LICENSE.txt for licensing terms.

usage()
{
	printf '%s\n' \
		'Usage: issue.sh open [-e|--editor] SHORT_SUBJECT' \
		'       issue.sh close ID|TICKET_FILE' \
		'       issue.sh help' \
		'       issue.sh -h | -H | --help' \
		'' \
		'Create an open ticket in the current directory.' \
		'Enter a title, then details terminated by end of input.' \
		'With -e or --editor, edit a temporary template instead.' \
		'EDITOR must name one executable, without arguments;' \
		'executable paths containing spaces are supported.' \
		'Edit the id (14 ASCII digits), subject (ASCII letters,' \
		'digits, _ or -) and title; keep status open.' \
		'Neither id nor subject may be empty.' \
		'Invalid EDITOR values exit with status 2.' \
		'' \
		'Close an open ticket by its full 14-digit ID or pathname.' \
		'Paths are absolute or relative to the current directory' \
		'and must identify a ticket in the current issues/open.' \
		'Close changes its status, moves it to issues/closed and' \
		'removes its bullet from ISSUES.md, preserving its filename.' \
		'Close requires Git and a ticket tracked in its index.' \
		'Close stages the rename and updated ISSUES.md; closed' \
		'metadata and dirty ticket details remain unstaged.' \
		'Open requires Git and stages' \
		'only the new ticket and updated ISSUES.md.' \
		'Missing or nonproject tickets exit with status 2.' \
		'If the issue list cannot be updated, close exits with' \
		'status 1 and leaves the original ticket open.'
}

error()
{
	printf 'issue.sh: ERROR: %s\n' "$2" >&2
	exit "$1"
}

check_subject()
{
	chars=abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789_-
	case $1 in
	''|*[!"$chars"]*)
		error "$2" \
			'Use only ASCII letters, digits, _ or -.'
		;;
	esac
}

check_id()
{
	[ "${#id}" -eq 14 ] ||
		error 1 'A ticket id must contain fourteen ASCII digits.'
	case $id in
	*[!0123456789]*)
		error 1 'A ticket id must contain fourteen ASCII digits.'
		;;
	esac
}

# Resolve external executables explicitly, excluding shell builtins and
# functions without interpreting EDITOR as a command line.
find_editor()
{
	[ -n "${EDITOR:-}" ] || error 2 'EDITOR must name an executable.'
	case $EDITOR in
	*/*) editor=$EDITOR ;;
	*)
		search_path=${PATH-}
		editor=
		while :; do
			directory=${search_path%%:*}
			candidate=${directory:-.}/$EDITOR
			if [ -f "$candidate" ] && [ -x "$candidate" ]; then
				editor=$candidate
				break
			fi
			case $search_path in
			*:*) search_path=${search_path#*:} ;;
			*) break ;;
			esac
		done
		;;
	esac
	[ -f "$editor" ] && [ -x "$editor" ] ||
		error 2 'EDITOR must name an executable, without arguments.'
	case $editor in
	/*) ;;
	*) editor=$(pwd -P)/$editor ;;
	esac
}

# Consume only the frontmatter with read.  cat preserves every body byte,
# including trailing whitespace and an absent final newline.
read_edit()
{
	IFS= read -r line && [ "$line" = --- ] ||
		error 1 'The edited ticket must start with frontmatter.'
	seen_id=0
	seen_subject=0
	seen_status=0
	while :; do
		IFS= read -r line ||
			error 1 'The edited frontmatter is incomplete.'
		case $line in
		---) break ;;
		'id: '*)
			[ "$seen_id" -eq 0 ] || error 1 'Duplicate ticket id.'
			id=${line#'id: '}
			seen_id=1
			;;
		'subject: '*)
			[ "$seen_subject" -eq 0 ] ||
				error 1 'Duplicate short subject.'
			subject=${line#'subject: '}
			seen_subject=1
			;;
		'status: '*)
			[ "$seen_status" -eq 0 ] ||
				error 1 'Duplicate ticket status.'
			[ "$line" = 'status: open' ] ||
				error 1 'The ticket status must remain open.'
			seen_status=1
			;;
		*) error 1 'Malformed ticket frontmatter.' ;;
		esac
	done
	[ "$seen_id$seen_subject$seen_status" = 111 ] ||
		error 1 'The ticket requires id, subject and status fields.'
	check_id
	check_subject "$subject" 1
	cat > "$work/body" || error 1 'Cannot read the edited ticket body.'
}

read_title()
{
	while IFS= read -r line || [ -n "$line" ]; do
		case $line in
		*[![:space:]]*) ;;
		*) continue ;;
		esac
		case $line in
		'#'[[:blank:]]*) title=${line#??} ;;
		*)
			error 1 \
				'The body must start with a top-level title.'
			;;
		esac
		case $title in
		*[![:space:]]*) return 0 ;;
		*) error 1 'The title must not be empty or whitespace-only.' ;;
		esac
	done
	error 1 'The ticket requires a top-level title.'
}

# Rewrite only the status record, leaving the remaining body unread.
read_close()
{
	IFS= read -r line && [ "$line" = --- ] ||
		error 1 'The ticket must start with frontmatter.'
	printf '%s\n' "$line" || error 1 'Cannot prepare the closed ticket.'
	seen_id=0
	seen_status=0
	while :; do
		IFS= read -r line ||
			error 1 'The ticket frontmatter is incomplete.'
		case $line in
		---)
			[ "$seen_id" -eq 1 ] ||
				error 1 'The ticket requires a matching id.'
			[ "$seen_status" -eq 1 ] ||
				error 1 'The ticket requires an open status.'
			printf '%s\n' "$line" && cat
			return
			;;
		'id: '*)
			[ "$seen_id" -eq 0 ] && [ "$line" = "id: $id" ] ||
				error 1 'The ticket requires one matching id.'
			seen_id=1
			;;
		'status: '*)
			[ "$seen_status" -eq 0 ] &&
				[ "$line" = 'status: open' ] ||
				error 1 'The ticket requires one open status.'
			seen_status=1
			line='status: closed'
			;;
		esac
		printf '%s\n' "$line" || error 1 'Cannot prepare the closed ticket.'
	done
}

# Keep the Git backend behind replaceable functions.  Stage privately so
# even an add that writes part of its index before failing is harmless.
vcs_require()
{
	[ "$(git rev-parse --is-inside-work-tree 2>/dev/null)" = true ]
}

vcs_begin()
{
	vcs_index=$(git rev-parse --git-path index) || return 1
	case $vcs_index in
	/*) ;;
	*) vcs_index=$(pwd -P)/$vcs_index ;;
	esac
	[ ! -L "$vcs_index" ] || return 1
	vcs_lock=$vcs_index.lock
	(set -C; : > "$vcs_lock") || return 1
	vcs_locked=1
	if [ -e "$vcs_index" ]; then
		[ -f "$vcs_index" ] || return 1
		cp -p "$vcs_index" "$work/vcs-original" || return 1
		cp -p "$work/vcs-original" "$work/vcs-index" || return 1
		vcs_had_index=1
	fi
}

vcs_stage()
{
	(
		GIT_INDEX_FILE=$work/vcs-index
		export GIT_INDEX_FILE
		git add -- "$@"
	)
}

vcs_publish()
{
	cat "$work/vcs-index" > "$vcs_lock" || return 1
	[ "$cancelled" -eq 0 ] || return 1
	# A failing rename may nevertheless have replaced the real index.
	vcs_installing=1
	mv -f "$vcs_lock" "$vcs_index" || return 1
	vcs_locked=0
}

# Invoked indirectly by cleanup's exit trap.
# shellcheck disable=SC2329
vcs_rollback()
{
	[ "$vcs_installing" -eq 1 ] || return 0
	if [ ! -e "$vcs_lock" ]; then
		vcs_locked=0
		(set -C; : > "$vcs_lock") || return 1
		vcs_locked=1
	fi
	if [ "$vcs_had_index" -eq 1 ]; then
		cat "$work/vcs-original" > "$vcs_lock" || return 1
		mv -f "$vcs_lock" "$vcs_index" || return 1
		vcs_locked=0
	else
		rm -f "$vcs_index" || return 1
	fi
	vcs_installing=0
}

# Invoked indirectly by cleanup's exit trap.
# shellcheck disable=SC2329
vcs_release()
{
	[ "$vcs_locked" -eq 0 ] || rm -f "$vcs_lock"
}

# Replace this wrapper to use another version control system.
vcs_move()
{
	(
		GIT_INDEX_FILE=$work/vcs-index
		export GIT_INDEX_FILE
		# Git can replace an indexed destination absent from the worktree.
		vcs_destination=$(git --literal-pathspecs ls-files -- "$2") ||
			return 1
		[ -z "$vcs_destination" ] || return 1
		git mv -- "$1" "$2"
	)
}

# Invoked indirectly by cleanup's exit trap.
# shellcheck disable=SC2329
rollback_open()
{
	rollback_failed=0
	vcs_rollback || rollback_failed=1
	if [ "$list_installing" -eq 1 ]; then
		if [ "$had_list" -eq 1 ]; then
			cmp -s "$index_stage/original" ISSUES.md ||
				mv -f "$index_stage/original" ISSUES.md ||
				rollback_failed=1
		else
			rm -f ISSUES.md || rollback_failed=1
		fi
	fi
	if [ "$published" -eq 1 ]; then
		rm -f "$file" || rollback_failed=1
	fi
	[ "$rollback_failed" -eq 0 ]
}

# Invoked indirectly by cleanup's exit trap.
# shellcheck disable=SC2329
rollback_close()
{
	rollback_failed=0
	if [ "$vcs_moved" -eq 1 ]; then
		# Reverse in the private index before restoring worktree bytes.
		# Do not overwrite or redirect into an obstructed source path.
		if [ ! -e "$source" ] && [ ! -L "$source" ] &&
			[ -f "$file" ] && [ ! -L "$file" ] &&
			vcs_move "$file" "$source" &&
			[ -f "$source" ] && [ ! -L "$source" ]; then
			vcs_moved=0
			cmp -s "$source_stage/$ticket_name" "$source" ||
				mv -f "$source_stage/$ticket_name" "$source" ||
				rollback_failed=1
		else
			rollback_failed=1
		fi
	fi
	# Try every independent restoration even if reversing the move failed.
	if [ "$list_installing" -eq 1 ]; then
		cmp -s "$index_stage/original" ISSUES.md ||
			mv -f "$index_stage/original" ISSUES.md || rollback_failed=1
	fi
	vcs_rollback || rollback_failed=1
	[ "$rollback_failed" -eq 0 ]
}

close_ticket()
{
	vcs_require || error 1 'Closing a ticket requires a Git worktree.'
	[ -f ISSUES.md ] && [ ! -L ISSUES.md ] ||
		error 1 'The issue list must be a regular file.'
	[ ! -e "$file" ] && [ ! -L "$file" ] ||
		error 1 'The closed ticket destination already exists.'
	[ ! -L issues/closed ] ||
		error 1 'The closed directory must not be a symbolic link.'
	mkdir ".leadnum-index.$$" || error 1 'Cannot stage the issue list.'
	index_stage=.leadnum-index.$$
	cp -p ISSUES.md "$index_stage/original" ||
		error 1 'Cannot preserve the issue list.'
	# Keep every non-matching line, including its original LF or EOF.
	{
		while :; do
			terminated=1
			IFS= read -r line || terminated=0
			[ "$terminated" -eq 1 ] || [ -n "$line" ] || break
			case $line in
			"* [$id]($source) - "*) ;;
			*)
				printf '%s' "$line" || exit 1
				if [ "$terminated" -eq 1 ]; then
					printf '\n' || exit 1
				fi
				;;
			esac
			[ "$terminated" -eq 1 ] || break
		done
	} < ISSUES.md > "$index_stage/index" ||
		error 1 'Cannot prepare the issue list.'

	# Keep an original hard link until the Git index commits.  Prepare the
	# closed bytes privately before moving the unchanged source with Git.
	# Defer signals across each publication and its ownership bookkeeping.
	cancelled=0
	trap 'cancelled=1' HUP INT TERM
	vcs_begin || error 1 'Cannot prepare version control staging.'
	if [ ! -d issues/closed ]; then
		mkdir issues/closed ||
			error 1 'Cannot create the closed directory.'
		created_closed=1
	fi
	mkdir "issues/open/.leadnum-close.$$" ||
		error 1 'Cannot stage the original ticket.'
	source_stage=issues/open/.leadnum-close.$$
	ticket_name=.leadnum-ticket.$$
	ln "$source" "$source_stage/$ticket_name" ||
		error 1 'Cannot preserve the original ticket.'
	mkdir "issues/closed/.leadnum-issue.$$" ||
		error 1 'Cannot stage the closed ticket.'
	ticket_stage=issues/closed/.leadnum-issue.$$
	read_close < "$source" > "$ticket_stage/$ticket_name" ||
		error 1 'Cannot prepare the closed ticket.'
	[ "$cancelled" -eq 0 ] || error 1 'Ticket closure cancelled.'
	[ ! -e "$file" ] && [ ! -L "$file" ] ||
		error 1 'The closed ticket destination already exists.'
	if vcs_move "$source" "$file"; then
		vcs_moved=1
	else
		# A failing VCS command may still have moved the worktree file.
		# Attempt reversal, keeping all recovery files if it cannot finish.
		if [ ! -e "$source" ] && [ ! -L "$source" ]; then
			vcs_moved=1
		fi
		error 1 'Cannot move the ticket with version control.'
	fi
	[ "$cancelled" -eq 0 ] || error 1 'Ticket closure cancelled.'
	[ -f "$file" ] && [ ! -L "$file" ] ||
		error 1 'The ticket destination is not a regular file.'
	# Replacing only the worktree file leaves its original index blob intact.
	mv -f "$ticket_stage/$ticket_name" "$file" ||
		error 1 'Cannot publish the closed ticket.'
	[ "$cancelled" -eq 0 ] || error 1 'Ticket closure cancelled.'
	list_installing=1
	mv -f "$index_stage/index" ISSUES.md ||
		error 1 'Cannot publish the issue list.'
	[ "$cancelled" -eq 0 ] || error 1 'Ticket closure cancelled.'
	vcs_stage ISSUES.md || error 1 'Cannot stage the issue list.'
	[ "$cancelled" -eq 0 ] || error 1 'Ticket closure cancelled.'
	vcs_publish || error 1 'Cannot publish version control staging.'
	# Only successful final index publication commits, even with a signal.
	committed=1
	exit 0
}

OPTIND=1
while getopts ':hH-:' option; do
	case $option in
	h|H) usage; exit 0 ;;
	-)
		case $OPTARG in
		help) usage; exit 0 ;;
		*) error 2 "Unknown option: --$OPTARG" ;;
		esac
		;;
	\?|:) error 2 "Invalid option: -$OPTARG" ;;
	esac
done
shift "$((OPTIND - 1))"

case ${1-} in
help) usage; exit 0 ;;
open|close) operation=$1; shift ;;
*) error 2 'Expected open, close or help.' ;;
esac
# Only editor flags are options here: help-looking subjects remain literal.
editor_mode=0
if [ "$operation" = close ]; then
	[ "$#" -eq 1 ] || error 2 'Expected one ticket id or pathname.'
	case $1 in
	*/*)
		[ -f "$1" ] && [ ! -L "$1" ] ||
			error 2 'The open ticket was not found.'
		# Resolve the operand from the invocation directory, not by basename.
		ticket_path=$1
		case $ticket_path in
		/*) ;;
		*) ticket_path=$(pwd -P)/$ticket_path ;;
		esac
		directory=$(CDPATH='' cd -P "${ticket_path%/*}" && pwd -P) ||
			error 2 'Cannot resolve the ticket directory.'
		open_directory=$(CDPATH='' cd -P issues/open && pwd -P) ||
			error 2 'The open ticket directory was not found.'
		[ "$directory" = "$open_directory" ] ||
			error 2 'The ticket is not open in this project.'
		source=issues/open/${1##*/}
		id=${source##*/}
		id=${id%%_*}
		;;
	*)
		id=$1
		source=
		;;
	esac
	[ "${#id}" -eq 14 ] || error 2 'Expected a fourteen-digit ticket id.'
	case $id in
	*[!0123456789]*) error 2 'Expected a fourteen-digit ticket id.' ;;
	esac
	if [ -z "$source" ]; then
		for existing in issues/open/"$id"_*.md; do
			[ -f "$existing" ] && [ ! -L "$existing" ] || continue
			[ -z "$source" ] || error 2 'The ticket id is ambiguous.'
			source=$existing
		done
	fi
	[ -n "$source" ] || error 2 'The open ticket was not found.'
	file=issues/closed/${source##*/}
else
	case ${1-} in
	-e|--editor) editor_mode=1; shift ;;
	esac
	[ "$#" -eq 1 ] || error 2 'Expected one short subject.'
	subject=$1
	check_subject "$subject" 2
	[ "$editor_mode" -eq 0 ] || find_editor
	vcs_require || error 1 'Opening a ticket requires a Git worktree.'
fi

# Keep temporary input private, without requiring caller configuration.
umask 077
LC_ALL=C
export LC_ALL
work=${TMPDIR:-.}/leadnum-issue.$$
case $work in
/*) ;;
*) work=$(pwd -P)/$work ;;
esac
mkdir "$work" || error 1 'Cannot create a temporary directory.'
index_stage=
ticket_stage=
source_stage=
vcs_moved=0
vcs_locked=0
vcs_had_index=0
vcs_installing=0
had_list=0
list_installing=0
published=0
committed=0
created_issues=0
created_open=0
created_closed=0
# Invoked indirectly by the exit trap.
# shellcheck disable=SC2329
cleanup()
{
	if [ "$operation" = close ] && [ "$committed" -eq 0 ]; then
		if ! rollback_close; then
			printf '%s %s %s %s\n' \
				'issue.sh: ERROR: Cannot restore the open ticket; recovery:' \
				"$source_stage/$ticket_name" "$index_stage" "$work" >&2
			# Do not delete the backup or other transaction artifacts.
			return
		fi
	fi
	if [ "$operation" = open ] && [ "$committed" -eq 0 ]; then
		if ! rollback_open; then
			printf '%s %s %s\n' \
				'issue.sh: ERROR: Cannot restore ticket creation; recovery:' \
				"$index_stage" "$work" >&2
			# Keep original bytes and index for manual recovery.
			return
		fi
	fi
	vcs_release || {
		printf 'issue.sh: ERROR: Cannot remove Git index lock: %s\n' \
			"$vcs_lock" >&2
		return
	}
	[ -z "$ticket_stage" ] || rm -rf "$ticket_stage"
	[ -z "$source_stage" ] || rm -rf "$source_stage"
	[ -z "$index_stage" ] || rm -rf "$index_stage"
	if [ "$committed" -eq 0 ]; then
		[ "$created_closed" -eq 0 ] || rmdir issues/closed 2>/dev/null
		[ "$created_open" -eq 0 ] || rmdir issues/open 2>/dev/null
		[ "$created_issues" -eq 0 ] || rmdir issues 2>/dev/null
	fi
	rm -rf "$work"
}
trap 'cleanup' 0
trap 'error 1 "Ticket creation cancelled."' HUP INT TERM

[ "$operation" != close ] || close_ticket

if [ "$editor_mode" -eq 0 ]; then
	printf '%s' 'Issue title: ' >&2
	IFS= read -r title || error 1 'Ticket creation cancelled.'
	case $title in
	*[![:space:]]*) ;;
	*) error 1 'The title must not be empty or whitespace-only.' ;;
	esac
	printf '%s\n' 'Issue details (end input to finish):' >&2
	cat > "$work/details" || error 1 'Cannot read ticket details.'
fi
id=$(TZ=UTC date +%Y%m%d%H%M%S) || error 1 'Cannot obtain a ticket id.'
check_id
if [ "$editor_mode" -eq 1 ]; then
	printf '%s\n' '---' "id: $id" "subject: $subject" \
		'status: open' '---' '' "# $subject" '' > "$work/template" ||
		error 1 'Cannot prepare the editor template.'
	"$editor" "$work/template" ||
		error 1 'The editor did not complete successfully.'
	[ -f "$work/template" ] && [ ! -L "$work/template" ] ||
		error 1 'The edited ticket must be a regular file.'
	read_edit < "$work/template"
	read_title < "$work/body"
else
	{
		printf '%s\n' '' "# $title" '' && cat "$work/details"
	} > "$work/body" || error 1 'Cannot prepare the ticket body.'
fi

# The whole id is reserved, regardless of its subject or ticket status.
while :; do
	reserved=0
	for existing in issues/open/"$id"_*.md issues/closed/"$id"_*.md; do
		if [ -e "$existing" ] || [ -L "$existing" ]; then
			reserved=1
			break
		fi
	done
	[ "$reserved" -eq 1 ] || break
	[ "$id" != 99999999999999 ] ||
		error 1 'No fourteen-digit ticket id remains.'
	# Floating-point formatting avoids integer width and octal parsing.
	id=$(printf '%s\n' "$id" | awk '{ printf "%014.0f", $0 + 1 }') ||
		error 1 'Cannot increment the ticket id.'
done
file=issues/open/${id}_${subject}.md

# Prepare the complete index beside its destination before publication.
if [ -e ISSUES.md ] || [ -L ISSUES.md ]; then
	[ -f ISSUES.md ] && [ ! -L ISSUES.md ] ||
		error 1 'The issue list must be a regular file.'
fi
mkdir ".leadnum-index.$$" || error 1 'Cannot stage the issue list.'
index_stage=.leadnum-index.$$
if [ -f ISSUES.md ]; then
	cp -p ISSUES.md "$index_stage/original" ||
		error 1 'Cannot preserve the issue list.'
	had_list=1
	cat ISSUES.md > "$index_stage/index" ||
		error 1 'Cannot read the issue list.'
	# read distinguishes a final LF without rewriting existing bytes.
	last_line=
	while IFS= read -r last_line; do :; done < "$index_stage/index"
	if [ -n "$last_line" ]; then
		printf '\n' >> "$index_stage/index" ||
			error 1 'Cannot separate the issue list entry.'
	fi
else
	printf '%s\n' '# Open tickets' '' > "$index_stage/index" ||
		error 1 'Cannot prepare the issue list.'
fi
printf '* [%s](%s) - %s\n' "$id" "$file" "$title" >> "$index_stage/index" ||
	error 1 'Cannot prepare the issue list entry.'

# Defer cancellation across directory creation and ownership bookkeeping.
cancelled=0
trap 'cancelled=1' HUP INT TERM
vcs_begin || error 1 'Cannot prepare version control staging.'
if [ ! -d issues ]; then
	mkdir issues || error 1 'Cannot create the ticket directory.'
	created_issues=1
fi
if [ ! -d issues/open ]; then
	mkdir issues/open || error 1 'Cannot create the open directory.'
	created_open=1
fi
if [ ! -d issues/closed ]; then
	mkdir issues/closed || error 1 'Cannot create the closed directory.'
	created_closed=1
fi
mkdir "issues/open/.leadnum-issue.$$" || error 1 'Cannot stage the ticket.'
ticket_stage=issues/open/.leadnum-issue.$$
ticket_name=.leadnum-ticket.$$
{
	printf '%s\n' '---' "id: $id" "subject: $subject" \
		'status: open' '---' &&
	cat "$work/body"
} > "$ticket_stage/$ticket_name" || error 1 'Cannot prepare the ticket.'

# A hard link publishes a complete file without overwriting any ticket.
[ "$cancelled" -eq 0 ] || error 1 'Ticket creation cancelled.'
ln "$ticket_stage/$ticket_name" "$file" ||
	error 1 'Cannot publish the ticket.'
# POSIX ln treats a directory destination as a container.  A successful
# link there belongs to us, but neither the directory nor symlink does.
if [ ! -f "$file" ] || [ -L "$file" ]; then
	[ ! -d "$file" ] || rm -f "$file/$ticket_name"
	error 1 'The ticket destination is not a regular file.'
fi
published=1
[ "$cancelled" -eq 0 ] || error 1 'Ticket creation cancelled.'
list_installing=1
mv -f "$index_stage/index" ISSUES.md ||
	error 1 'Cannot publish the issue list.'
[ "$cancelled" -eq 0 ] || error 1 'Ticket creation cancelled.'
vcs_stage "$file" ISSUES.md || error 1 'Cannot stage the ticket and issue list.'
[ "$cancelled" -eq 0 ] || error 1 'Ticket creation cancelled.'
vcs_publish || error 1 'Cannot publish version control staging.'
# Success requires both worktree files and the complete staged index.
committed=1
exit 0
