#!/bin/sh
# See LICENSE.txt for licensing terms.

usage()
{
	printf '%s\n' \
		'Usage: issue.sh add [-e|--editor] SHORT_SUBJECT' \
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
		'Invalid EDITOR values exit with status 2.'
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
add) shift ;;
*) error 2 'Expected add or help.' ;;
esac
# Only editor flags are options here: help-looking subjects remain literal.
editor_mode=0
case ${1-} in
-e|--editor) editor_mode=1; shift ;;
esac
[ "$#" -eq 1 ] || error 2 'Expected one short subject.'
subject=$1
check_subject "$subject" 2
[ "$editor_mode" -eq 0 ] || find_editor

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
published=0
committed=0
created_issues=0
created_open=0
created_closed=0
# Invoked indirectly by the exit trap.
# shellcheck disable=SC2329
cleanup()
{
	if [ "$published" -eq 1 ] && [ "$committed" -eq 0 ]; then
		rm -f "$file"
	fi
	[ -z "$ticket_stage" ] || rm -rf "$ticket_stage"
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
mv -f "$index_stage/index" ISSUES.md ||
	error 1 'Cannot publish the issue list.'
# A successful index rename commits both files, even with a pending signal.
committed=1
exit 0
