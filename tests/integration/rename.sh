#!/bin/sh
# See LICENSE.txt for licensing terms.
# Exercise positional rename mode through the built executable only.

set -eu

fail()
{
	printf '%s\n' "ERROR: $*" >&2
	exit 1
}

# Resolve paths before changing to a disposable working directory.
root=$(CDPATH='' cd -P "$(dirname "$0")/../.." && pwd) || exit 1
program=${1:-$root/leadnum}
case $# in
0|1) ;;
*) fail "Usage: sh $0 [executable]" ;;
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
work=$base/leadnum-rename.$$
mkdir "$work" || fail "Cannot create test directory: $work"
# Restore search permission removed by permission cases before removal.
trap 'chmod -R u+rwx "$work" 2>/dev/null; rm -rf "$work"' 0
trap 'exit 1' HUP INT TERM
work=$(CDPATH='' cd -P "$work" && pwd) || exit 1

# Non-ASCII characters are written as UTF-8 octal escapes so that this
# script stays ASCII and independent of the editor's encoding.
fw0=$(printf '\357\274\220')			# U+FF10 FULLWIDTH DIGIT ZERO
fw1=$(printf '\357\274\221')			# U+FF11
fw2=$(printf '\357\274\222')			# U+FF12
fw3=$(printf '\357\274\223')			# U+FF13
fw5=$(printf '\357\274\225')			# U+FF15
fw_paren_l=$(printf '\357\274\210')		# U+FF08
fw_paren_r=$(printf '\357\274\211')		# U+FF09
fw_square_l=$(printf '\357\274\273')		# U+FF3B
fw_square_r=$(printf '\357\274\275')		# U+FF3D
lenticular_l=$(printf '\343\200\220')		# U+3010
lenticular_r=$(printf '\343\200\221')		# U+3011
tortoise_l=$(printf '\343\200\224')		# U+3014
tortoise_r=$(printf '\343\200\225')		# U+3015
circled_1=$(printf '\342\221\240')		# U+2460
circled_3=$(printf '\342\221\242')		# U+2462
circled_20=$(printf '\342\221\263')		# U+2473
circled_0=$(printf '\342\223\252')		# U+24EA
circled_21=$(printf '\343\211\221')		# U+3251
circled_35=$(printf '\343\211\237')		# U+325F
circled_36=$(printf '\343\212\261')		# U+32B1
circled_50=$(printf '\343\212\277')		# U+32BF
paren_1=$(printf '\342\221\264')		# U+2474
paren_20=$(printf '\342\222\207')		# U+2487
stop_1=$(printf '\342\222\210')			# U+2488
stop_3=$(printf '\342\222\212')			# U+248A
stop_20=$(printf '\342\222\233')		# U+249B
double_1=$(printf '\342\223\265')		# U+24F5
double_10=$(printf '\342\223\276')		# U+24FE
negative_0=$(printf '\342\223\277')		# U+24FF
dingbat_neg_1=$(printf '\342\235\266')		# U+2776
dingbat_neg_10=$(printf '\342\235\277')		# U+277F
dingbat_sans_1=$(printf '\342\236\200')		# U+2780
dingbat_sans_10=$(printf '\342\236\211')	# U+2789
dingbat_neg_sans_1=$(printf '\342\236\212')	# U+278A
dingbat_neg_sans_10=$(printf '\342\236\223')	# U+2793
negative_11=$(printf '\342\223\253')		# U+24EB
negative_20=$(printf '\342\223\264')		# U+24F4
nbsp=$(printf '\302\240')			# U+00A0 NO-BREAK SPACE
ideo_space=$(printf '\343\200\200')		# U+3000 IDEOGRAPHIC SPACE
fw_stop=$(printf '\357\274\216')		# U+FF0E FULLWIDTH FULL STOP
ideo_stop=$(printf '\343\200\202')		# U+3002 IDEOGRAPHIC FULL STOP
ideo_comma=$(printf '\343\200\201')		# U+3001 IDEOGRAPHIC COMMA
katakana_dot=$(printf '\343\203\273')		# U+30FB KATAKANA MIDDLE DOT
fw_hyphen=$(printf '\357\274\215')		# U+FF0D FULLWIDTH HYPHEN-MINUS
em_dash=$(printf '\342\200\224')		# U+2014 EM DASH
en_dash=$(printf '\342\200\223')		# U+2013 EN DASH
fw_colon=$(printf '\357\274\232')		# U+FF1A FULLWIDTH COLON
wave_dash=$(printf '\343\200\234')		# U+301C WAVE DASH
fw_tilde=$(printf '\357\275\236')		# U+FF5E FULLWIDTH TILDE
dai=$(printf '\347\254\254')			# U+7B2C CJK ideograph "dai"
super_3=$(printf '\302\263')			# U+00B3 SUPERSCRIPT THREE
sub_3=$(printf '\342\202\203')			# U+2083 SUBSCRIPT THREE
roman_3=$(printf '\342\205\242')		# U+2162 ROMAN NUMERAL THREE
circled_ideo_1=$(printf '\343\212\200')		# U+3280 CIRCLED IDEOGRAPH ONE
partnership=$(printf '\343\211\220')		# U+3250, before circled 21
telegraph_1=$(printf '\343\213\200')		# U+32C0, after circled 50
circled_z=$(printf '\342\223\251')		# U+24E9, before circled 0
nel=$(printf '\302\205')			# U+0085 NEXT LINE (Cc)
zwsp=$(printf '\342\200\213')			# U+200B ZERO WIDTH SPACE (Cf)
shy=$(printf '\302\255')			# U+00AD SOFT HYPHEN (Cf)
bom=$(printf '\357\273\277')			# U+FEFF (Cf)
line_sep=$(printf '\342\200\250')		# U+2028 LINE SEPARATOR (Zl)
para_sep=$(printf '\342\200\251')		# U+2029 PARAGRAPH SEPARATOR (Zp)
fw_a=$(printf '\357\275\201')			# U+FF41 FULLWIDTH SMALL A
kana_note=$(printf '\343\203\216\343\203\274\343\203\210')	# "noto"

count=0
failed=0
skipped=0
root_user=0
[ "$(id -u)" -ne 0 ] || root_user=1

# Start a case in its own directory with empty expectations.
begin()
{
	name=$1
	count=$((count + 1))
	case_dir=$work/case.$count
	mkdir "$case_dir"
	run_dir=$case_dir
	run_locale=
	stderr_target=
	stderr_alternative=
	stdout_target=$work/stdout
	stdout_pipe=0
	ok=1
	: > "$work/expected-stdout"
	: > "$work/expected-stderr"
}

note()
{
	printf '  %s\n' "$*" >&2
	ok=0
}

show()
{
	printf '  %s\n' "$1" >&2
	sed -n 'l' "$2" | sed 's/^/    /' >&2
}

# Each regular file records its original relative name as contents.
make_file()
{
	for path do
		printf 'content of %s\n' "$path" > "$case_dir/$path"
	done
}

make_dir()
{
	for path do
		mkdir "$case_dir/$path"
	done
}

make_link()
{
	ln -s "$1" "$case_dir/$2"
}

make_fifo()
{
	mkfifo "$case_dir/$1"
}

expect_error()
{
	printf 'leadnum: ERROR: %s\n' "$1" >> "$work/expected-stderr"
}

expect_warning()
{
	printf 'leadnum: WARN: %s\n' "$1" >> "$work/expected-stderr"
}

# Arguments contain the escaped fields, not literal filesystem names.
expect_rename()
{
	printf 'renamed: "%s" -> "%s"\n' "$1" "$2" \
		>> "$work/expected-stdout"
}

# Buffering may expose a device failure at the write or explicit flush.
# Both alternatives require exactly one diagnostic after any warnings.
expect_output_failure()
{
	stderr_alternative=$work/expected-flush-stderr
	cp "$work/expected-stderr" "$stderr_alternative"
	expect_error "Cannot write standard output: $1."
	printf 'leadnum: ERROR: Cannot flush standard output: %s.\n' \
		"$1" >> "$stderr_alternative"
}

# The arguments of these helpers are already quoted-field contents.
no_match()
{
	expect_warning "Skipping \"$1\": No matching leading number."
}

canonical()
{
	expect_warning "Skipping \"$1\": Already in canonical form."
}

unsupported()
{
	expect_warning "Skipping \"$1\": Unsupported file type."
}

exists_error()
{
	expect_error "Cannot rename \"$1\" to \"$2\": Destination already exists as a regular file."
}

run()
{
	expected_status=$1
	shift
	status=0
	(
		cd "$run_dir" || exit 1
		if [ -n "$run_locale" ]; then
			LC_ALL=$run_locale
			export LC_ALL
		fi
		exec 2> "${stderr_target:-$work/stderr}"
		if [ "$stdout_pipe" -eq 1 ]; then
			exec 1>&3
		else
			exec 1> "$stdout_target"
		fi
		exec "$program" "$@"
	) < /dev/null || status=$?
	if [ "$status" -ne "$expected_status" ]; then
		note "Expected status $expected_status; got $status."
	fi
	if [ "$stdout_pipe" -eq 0 ] &&
		[ "$stdout_target" = "$work/stdout" ] &&
		! cmp -s "$work/expected-stdout" "$work/stdout"; then
		note 'Unexpected standard output.'
		show 'Expected:' "$work/expected-stdout"
		show 'Actual:' "$work/stdout"
	fi
	if [ -z "$stderr_target" ] &&
		! cmp -s "$work/expected-stderr" "$work/stderr"; then
		if [ -z "$stderr_alternative" ] ||
			! cmp -s "$stderr_alternative" "$work/stderr"; then
			note 'Unexpected standard error.'
			show 'Expected:' "$work/expected-stderr"
			show 'Actual:' "$work/stderr"
		fi
	fi
}

# List every expected entry relative to the case directory.
expect_tree()
{
	{
		printf '%s\n' .
		for path do
			printf './%s\n' "$path"
		done
	} | LC_ALL=C sort > "$work/expected-tree"
	(cd "$case_dir" && find . -print) | LC_ALL=C sort > "$work/tree"
	if ! cmp -s "$work/expected-tree" "$work/tree"; then
		note 'Unexpected directory contents.'
		show 'Expected:' "$work/expected-tree"
		show 'Actual:' "$work/tree"
	fi
}

# Check that a regular file holds the contents created for an origin.
expect_file()
{
	path=$1
	origin=${2:-$1}
	if [ -h "$case_dir/$path" ] || [ ! -f "$case_dir/$path" ]; then
		note "Not a regular file: $path"
		return 0
	fi
	printf 'content of %s\n' "$origin" > "$work/expected-content"
	if ! cmp -s "$work/expected-content" "$case_dir/$path"; then
		note "Unexpected contents in $path; expected those of $origin."
	fi
}

expect_link()
{
	path=$1
	target=$2
	if [ ! -h "$case_dir/$path" ]; then
		note "Not a symbolic link: $path"
		return 0
	fi
	listing=$(ls -ld "$case_dir/$path")
	if [ "${listing#* -> }" != "$target" ]; then
		note "Link $path does not point to $target."
	fi
}

finish()
{
	if [ "$ok" -eq 1 ]; then
		printf 'ok %s - %s\n' "$count" "$name"
	else
		printf 'not ok %s - %s\n' "$count" "$name"
		failed=$((failed + 1))
	fi
}

skip()
{
	count=$((count + 1))
	skipped=$((skipped + 1))
	printf 'ok %s - %s # SKIP %s\n' "$count" "$1" "$2"
}

# A single file renamed silently in the case directory.
rename_case()
{
	begin "$1"
	make_file "$2"
	run 0 "$2"
	expect_tree "$3"
	expect_file "$3" "$2"
	finish
}

# A single file skipped with WARN-04; the optional third argument is
# the quoted-field contents when escaping changes the name.
no_match_case()
{
	begin "$1"
	make_file "$2"
	no_match "${3:-$2}"
	run 0 "$2"
	expect_tree "$2"
	expect_file "$2"
	finish
}

canonical_case()
{
	begin "$1"
	make_file "$2"
	canonical "$2"
	run 0 "$2"
	expect_tree "$2"
	expect_file "$2"
	finish
}

# Command-line errors must leave the fixture untouched.
cli_case()
{
	label=$1
	cli_status=$2
	message=$3
	shift 3
	begin "$label"
	make_file '03 a.txt' list
	expect_error "$message"
	run "$cli_status" "$@"
	expect_tree '03 a.txt' list
	expect_file '03 a.txt'
	expect_file list
	finish
}

# Number syntax: ASCII and fullwidth digit runs.
rename_case 'Leading zeroes are removed' '03 notes.txt' '3 notes.txt'
rename_case 'A glued remainder gains a space' '3notes.txt' '3 notes.txt'
rename_case 'An all-zero run becomes 0' '000 zero.txt' '0 zero.txt'
rename_case 'A fullwidth digit becomes ASCII' \
	"$fw3 notes.txt" '3 notes.txt'
rename_case 'Fullwidth leading zeroes are removed' \
	"$fw0$fw3 notes.txt" '3 notes.txt'
rename_case 'A fullwidth all-zero run becomes 0' \
	"$fw0${fw0}x.txt" '0 x.txt'
rename_case 'Fullwidth digits with a fullwidth full stop' \
	"$fw1$fw2${fw_stop}notes.txt" '12 notes.txt'
rename_case 'A fullwidth run followed by an ordinal is still a number' \
	"${fw3}rd x.txt" '3 rd x.txt'
rename_case 'A lone s is not an ordinal postfix' '3s.txt' '3 s.txt'
rename_case 'Number-like text in the remainder is unchanged' \
	'3No.4.txt' '3 No.4.txt'
long_zeroes=
long_digits=
i=0
while [ "$i" -lt 15 ]; do
	long_zeroes=${long_zeroes}0000
	long_digits=${long_digits}1234567890
	i=$((i + 1))
done
rename_case 'A 150-digit run is kept as a string' \
	"$long_zeroes$long_digits x.txt" "$long_digits x.txt"
rename_case 'A run above 64 bits does not overflow' \
	'018446744073709551617x.txt' '18446744073709551617 x.txt'

# Number syntax: decimal and range numbers.
rename_case 'A decimal number loses integral leading zeroes' \
	'03.5 report.txt' '3.5 report.txt'
rename_case 'A glued decimal number gains a space' \
	'3.5notes.txt' '3.5 notes.txt'
rename_case 'A fullwidth decimal number becomes ASCII' \
	"$fw3.$fw5 report.txt" '3.5 report.txt'
rename_case 'A range number loses leading zeroes' \
	'03-05 sections.txt' '3-5 sections.txt'
rename_case 'A glued range number gains a space' \
	'3-5notes.txt' '3-5 notes.txt'
rename_case 'A wrapped range number' \
	'(3-5) articles.txt' '3-5 articles.txt'
rename_case 'A wrapped decimal number' '[3.5] x.txt' '3.5 x.txt'

# Number syntax: wrappers and closing parentheses.
rename_case 'ASCII parentheses' '(3) a.txt' '3 a.txt'
rename_case 'Fullwidth parentheses' \
	"${fw_paren_l}3$fw_paren_r a.txt" '3 a.txt'
rename_case 'ASCII square brackets' '[3] a.txt' '3 a.txt'
rename_case 'Fullwidth square brackets' \
	"${fw_square_l}3$fw_square_r a.txt" '3 a.txt'
rename_case 'Black lenticular brackets' \
	"${lenticular_l}3$lenticular_r a.txt" '3 a.txt'
rename_case 'Tortoise shell brackets' \
	"${tortoise_l}3$tortoise_r a.txt" '3 a.txt'
rename_case 'A zero-padded wrapper with a glued remainder' \
	'(03)notes.txt' '3 notes.txt'
rename_case 'A wrapper around fullwidth digits' \
	"$lenticular_l$fw1$fw2${lenticular_r}notes.txt" '12 notes.txt'
rename_case 'A wrapper followed by a full stop separator' \
	'(3).notes.txt' '3 notes.txt'
rename_case 'A closing parenthesis with a space' \
	'3) notes.txt' '3 notes.txt'
rename_case 'A closing parenthesis with a glued remainder' \
	'3)notes.txt' '3 notes.txt'
rename_case 'A fullwidth closing parenthesis' \
	"3${fw_paren_r}notes.txt" '3 notes.txt'
rename_case 'A zero-padded closing-parenthesis form' \
	'03) x.txt' '3 x.txt'
rename_case 'A range with a closing parenthesis' \
	'3-5) x.txt' '3-5 x.txt'

# Number syntax: single-character forms, including range boundaries.
single_case()
{
	rename_case "Single-character form $1 is $3" "$2 a.txt" "$3 a.txt"
}
single_case U+2460 "$circled_1" 1
single_case U+2473 "$circled_20" 20
single_case U+24EA "$circled_0" 0
single_case U+3251 "$circled_21" 21
single_case U+325F "$circled_35" 35
single_case U+32B1 "$circled_36" 36
single_case U+32BF "$circled_50" 50
single_case U+2474 "$paren_1" 1
single_case U+2487 "$paren_20" 20
single_case U+2488 "$stop_1" 1
single_case U+249B "$stop_20" 20
single_case U+24F5 "$double_1" 1
single_case U+24FE "$double_10" 10
single_case U+24FF "$negative_0" 0
single_case U+2776 "$dingbat_neg_1" 1
single_case U+277F "$dingbat_neg_10" 10
single_case U+2780 "$dingbat_sans_1" 1
single_case U+2789 "$dingbat_sans_10" 10
single_case U+278A "$dingbat_neg_sans_1" 1
single_case U+2793 "$dingbat_neg_sans_10" 10
single_case U+24EB "$negative_11" 11
single_case U+24F4 "$negative_20" 20
rename_case 'A circled number with a fullwidth full stop' \
	"$circled_3${fw_stop}third_section.txt" '3 third_section.txt'
rename_case 'A number-period form with a space' \
	"$stop_3 third_section.txt" '3 third_section.txt'
rename_case 'A number-period form with a glued remainder' \
	"${stop_3}notes.txt" '3 notes.txt'
rename_case 'A circled number with a glued remainder' \
	"${circled_3}notes.txt" '3 notes.txt'
rename_case 'A circled number with an ideographic space' \
	"$circled_3${ideo_space}notes.txt" '3 notes.txt'

# Number syntax: one separator of each class.
separator_case()
{
	rename_case "Separator $1" "3$2notes.txt" '3 notes.txt'
}
separator_case 'U+00A0 NO-BREAK SPACE' "$nbsp"
separator_case 'U+3000 IDEOGRAPHIC SPACE' "$ideo_space"
separator_case 'U+002E FULL STOP' .
separator_case 'U+FF0E FULLWIDTH FULL STOP' "$fw_stop"
separator_case 'U+3002 IDEOGRAPHIC FULL STOP' "$ideo_stop"
separator_case 'U+3001 IDEOGRAPHIC COMMA' "$ideo_comma"
separator_case 'U+30FB KATAKANA MIDDLE DOT' "$katakana_dot"
separator_case 'U+002D HYPHEN-MINUS' -
separator_case 'U+FF0D FULLWIDTH HYPHEN-MINUS' "$fw_hyphen"
separator_case 'U+2014 EM DASH' "$em_dash"
separator_case 'U+2013 EN DASH' "$en_dash"
separator_case 'U+005F LOW LINE' _
separator_case 'U+003A COLON' :
separator_case 'U+FF1A FULLWIDTH COLON' "$fw_colon"
rename_case 'A full stop separator before an extension' \
	'3.file.txt' '3 file.txt'
rename_case 'A full stop and one space' '3. file.txt' '3 file.txt'
rename_case 'A full stop and space before a hyphen' \
	'3. -third' '3 -third'
rename_case 'An ideographic comma and one space' \
	"3$ideo_comma third.txt" '3 third.txt'
rename_case 'A hyphen and one no-break space' \
	"3-${nbsp}x.txt" '3 x.txt'
rename_case 'A fullwidth colon and one ideographic space' \
	"3$fw_colon${ideo_space}x.txt" '3 x.txt'
rename_case 'A low line and one space' '3_ x.txt' '3 x.txt'
rename_case 'A full stop and space before a digit' \
	'3. 5 notes.txt' '3 5 notes.txt'
rename_case 'An en dash is a separator, not a range' \
	"3${en_dash}5 notes.txt" '3 5 notes.txt'

# Number syntax: names without a matching leading number.
no_match_case 'Two punctuation separators do not match' '3.-third'
no_match_case 'Two spaces do not match' '3  third'
no_match_case 'A no-break space and a space do not match' \
	"3$nbsp third"
no_match_case 'An ASCII digit then a fullwidth digit' "3${fw3}x"
no_match_case 'A fullwidth digit then an ASCII digit' "${fw3}3x"
no_match_case 'A wave dash range' "3${wave_dash}5 x"
no_match_case 'A wave dash before text' "3${wave_dash}third"
no_match_case 'A fullwidth tilde range' "3${fw_tilde}5 x"
no_match_case 'A fullwidth run then a wave dash' "$fw3${wave_dash}5 x"
no_match_case 'An ordinal postfix with a space' '3rd file.txt'
no_match_case 'An upper-case glued ordinal postfix' '3RDfile'
no_match_case 'Ordinal postfix st' '1st x.txt'
no_match_case 'Ordinal postfix nd' '2nd x.txt'
no_match_case 'Ordinal postfix th' '4th x.txt'
no_match_case 'A mixed-case ordinal postfix without pairing' \
	'11Th x.txt'
no_match_case 'An ordinal postfix followed by a full stop' '3rd.'
no_match_case 'A wrapper with inner spaces' '( 3 )x'
no_match_case 'Mismatched ASCII and fullwidth parentheses' \
	"(3${fw_paren_r}x"
no_match_case 'Mismatched parenthesis and bracket' '(3]x'
no_match_case 'A single-character form followed by a digit' \
	"${circled_3}3x"
no_match_case 'A wrapped single-character form' "($circled_3)x"
no_match_case 'A prefix ideograph' "${dai}3x"
no_match_case 'A No. prefix' 'No.3 x'
no_match_case 'A number-sign prefix' '#3 x'
no_match_case 'An n. prefix' 'n.3 x'
no_match_case 'A name that is only a number' '3'
no_match_case 'A name that is only a circled number' "$circled_3"
no_match_case 'A name that is only a number-period form' "$stop_3"
no_match_case 'A name that is only a wrapped number' '(3)'
no_match_case 'A leading full stop' '.3 x'
no_match_case 'A leading space' ' 3 x'
no_match_case 'A superscript digit' "$super_3 x"
no_match_case 'A subscript digit' "$sub_3 x"
no_match_case 'A Roman numeral' "$roman_3 x"
no_match_case 'A circled ideograph' "$circled_ideo_1 x"
no_match_case 'U+3250 just before circled 21' "$partnership x"
no_match_case 'U+32C0 just after circled 50' "$telegraph_1 x"
no_match_case 'U+24E9 just before circled 0' "$circled_z x"
no_match_case 'A name without digits' 'notes.txt'

# Number syntax: names already in canonical form.
canonical_case 'A canonical name is skipped' '3 notes.txt'
canonical_case 'A canonical decimal number is skipped' '3.5 notes.txt'
canonical_case 'A canonical range number is skipped' '3-5 notes.txt'
canonical_case 'A canonical name with a digit remainder is skipped' \
	'3 5 notes.txt'
canonical_case 'A canonical zero is skipped' '0 zero.txt'
canonical_case 'A canonical run above 64 bits is skipped' \
	'18446744073709551616 x.txt'

# Paths: directory spellings and the invocation directory.
subdir_case()
{
	begin "$1"
	make_dir sub
	make_file 'sub/03 a.txt'
	run 0 "$2"
	expect_tree sub 'sub/3 a.txt'
	expect_file 'sub/3 a.txt' 'sub/03 a.txt'
	finish
}
subdir_case 'A relative subdirectory path' 'sub/03 a.txt'
subdir_case 'A dot-slash subdirectory path' './sub/03 a.txt'
subdir_case 'A dot-dot subdirectory path' 'sub/../sub/03 a.txt'
subdir_case 'A doubled slash subdirectory path' 'sub//03 a.txt'
begin 'An absolute path'
make_dir sub
make_file 'sub/03 a.txt'
run 0 "$case_dir/sub/03 a.txt"
expect_tree sub 'sub/3 a.txt'
expect_file 'sub/3 a.txt' 'sub/03 a.txt'
finish

begin 'A relative path is based on the invocation directory'
make_dir sub
make_file '03 a.txt' 'sub/03 a.txt'
run_dir=$case_dir/sub
run 0 '../03 a.txt'
expect_tree '3 a.txt' sub 'sub/03 a.txt'
expect_file '3 a.txt' '03 a.txt'
expect_file 'sub/03 a.txt'
finish

begin 'A path through a directory symlink renames in the target'
make_dir real
make_link real link
make_file 'real/03 a.txt'
run 0 'link/03 a.txt'
expect_tree real link 'real/3 a.txt'
expect_file 'real/3 a.txt' 'real/03 a.txt'
expect_link link real
finish

begin 'Messages keep a dot-dot directory spelling'
make_dir sub
make_file 'sub/03 a.txt' 'sub/3 a.txt'
exists_error './sub/../sub/03 a.txt' './sub/../sub/3 a.txt'
run 17 './sub/../sub/03 a.txt'
expect_tree sub 'sub/03 a.txt' 'sub/3 a.txt'
expect_file 'sub/03 a.txt'
expect_file 'sub/3 a.txt'
finish

begin 'Messages keep a doubled slash spelling'
make_dir sub
make_file 'sub/03 a.txt' 'sub/3 a.txt'
exists_error 'sub//03 a.txt' 'sub//3 a.txt'
run 17 'sub//03 a.txt'
expect_tree sub 'sub/03 a.txt' 'sub/3 a.txt'
expect_file 'sub/03 a.txt'
expect_file 'sub/3 a.txt'
finish

begin 'Messages keep an absolute spelling'
make_file '03 a.txt' '3 a.txt'
exists_error "$case_dir/03 a.txt" "$case_dir/3 a.txt"
run 17 "$case_dir/03 a.txt"
expect_tree '03 a.txt' '3 a.txt'
expect_file '03 a.txt'
expect_file '3 a.txt'
finish

begin 'Warnings keep an absolute spelling'
make_dir sub
make_file sub/notes.txt
no_match "$case_dir/sub/notes.txt"
run 0 "$case_dir/sub/notes.txt"
expect_tree sub sub/notes.txt
expect_file sub/notes.txt
finish

# Deduplication by absolute pathname.
begin 'Three spellings of one file are renamed once'
make_file '03 a.txt'
run 0 '03 a.txt' './03 a.txt' "$case_dir/03 a.txt"
expect_tree '3 a.txt'
expect_file '3 a.txt' '03 a.txt'
finish

begin 'A deduplicated warning uses the first-seen spelling'
make_dir sub
make_file notes.txt
no_match ./notes.txt
run 0 ./notes.txt notes.txt sub/../notes.txt
expect_tree notes.txt sub
expect_file notes.txt
finish

begin 'A different first spelling is used when it comes first'
make_dir sub
make_file notes.txt
no_match sub/../notes.txt
run 0 sub/../notes.txt ./notes.txt notes.txt
expect_tree notes.txt sub
expect_file notes.txt
finish

begin 'An intermediate directory symlink is deduplicated'
make_dir real
make_link real link
make_file real/notes.txt
no_match link/notes.txt
run 0 link/notes.txt real/notes.txt
expect_tree real link real/notes.txt
expect_file real/notes.txt
finish

begin 'The real directory spelling wins when it comes first'
make_dir real
make_link real link
make_file real/notes.txt
no_match real/notes.txt
run 0 real/notes.txt link/notes.txt
expect_tree real link real/notes.txt
expect_file real/notes.txt
finish

begin 'A file reached through a directory symlink is renamed once'
make_dir real
make_link real link
make_file 'real/03 a.txt'
run 0 'link/03 a.txt' 'real/03 a.txt'
expect_tree real link 'real/3 a.txt'
expect_file 'real/3 a.txt' 'real/03 a.txt'
finish

begin 'A final symlink is not merged with its target'
make_file notes.txt
make_link notes.txt link.txt
no_match link.txt
no_match notes.txt
run 0 notes.txt link.txt
expect_tree link.txt notes.txt
expect_file notes.txt
expect_link link.txt notes.txt
finish

begin 'Hard links are not merged'
make_file x.txt
ln "$case_dir/x.txt" "$case_dir/y.txt"
no_match x.txt
no_match y.txt
run 0 y.txt x.txt
expect_tree x.txt y.txt
expect_file x.txt
expect_file y.txt x.txt
finish

name='Names differing only in case are distinct'
make_case_names=1
begin "$name"
make_file notes.txt
if [ -e "$case_dir/Notes.txt" ]; then
	make_case_names=0
else
	make_file Notes.txt
	[ -f "$case_dir/notes.txt" ] && [ -f "$case_dir/Notes.txt" ] &&
		[ "$(ls "$case_dir" | wc -l)" -eq 2 ] || make_case_names=0
fi
if [ "$make_case_names" -eq 1 ]; then
	no_match Notes.txt
	no_match notes.txt
	run 0 notes.txt Notes.txt
	expect_tree Notes.txt notes.txt
	finish
else
	count=$((count - 1))
	skip "$name" 'case-insensitive filesystem'
fi

# Processing order by absolute pathname in C byte order.
begin 'Warnings follow sorted order, not input order'
make_file a.txt b.txt
no_match a.txt
no_match b.txt
run 0 b.txt a.txt
expect_tree a.txt b.txt
finish

begin 'Hyphen, full stop and slash sort in byte order'
make_dir sub
make_file sub/x.txt sub.txt sub-x.txt
no_match sub-x.txt
no_match sub.txt
no_match sub/x.txt
run 0 sub/x.txt sub.txt sub-x.txt
expect_tree sub sub/x.txt sub.txt sub-x.txt
finish

begin 'Non-ASCII names sort after ASCII by UTF-8 bytes'
make_file "$fw_a.txt" b.txt Z.txt
no_match Z.txt
no_match b.txt
no_match "$fw_a.txt"
run 0 "$fw_a.txt" b.txt Z.txt
expect_tree "$fw_a.txt" b.txt Z.txt
finish

begin 'Sorting ignores the locale'
make_file a.txt B.txt _c.txt
no_match B.txt
no_match _c.txt
no_match a.txt
run_locale=en_US.UTF-8
run 0 a.txt _c.txt B.txt
expect_tree a.txt B.txt _c.txt
finish

begin 'The first sorted input wins a shared destination'
make_file '03 a.txt' 3a.txt
exists_error 3a.txt '3 a.txt'
run 17 3a.txt '03 a.txt'
expect_tree '3 a.txt' 3a.txt
expect_file '3 a.txt' '03 a.txt'
expect_file 3a.txt
finish

begin 'A link renamed first is replaced by a later input'
make_file target.txt 3a.txt
make_link target.txt '03 a.txt'
run 0 3a.txt '03 a.txt'
expect_tree '3 a.txt' target.txt
expect_file '3 a.txt' 3a.txt
expect_file target.txt
finish

# Symbolic links as sources.
begin 'A symlink is renamed as a link'
make_file target.txt
make_link target.txt '03 link.txt'
run 0 '03 link.txt'
expect_tree '3 link.txt' target.txt
expect_link '3 link.txt' target.txt
expect_file target.txt
finish

begin 'A symlink to a numbered file keeps its target name'
make_dir sub
make_file '5. realfile.txt'
make_link '../5. realfile.txt' 'sub/3. link.txt'
run 0 'sub/3. link.txt'
expect_tree '5. realfile.txt' sub 'sub/3 link.txt'
expect_link 'sub/3 link.txt' '../5. realfile.txt'
expect_file '5. realfile.txt'
finish

begin 'A broken symlink is renamed as a link'
make_link missing-target '03 broken'
run 0 '03 broken'
expect_tree '3 broken'
expect_link '3 broken' missing-target
finish

begin 'A symlink to a directory is renamed as a link'
make_dir realdir
make_link realdir '03 dir'
run 0 '03 dir'
expect_tree '3 dir' realdir
expect_link '3 dir' realdir
finish

begin 'A symlink to a FIFO is renamed as a link'
make_fifo fifo
make_link fifo '03 fifo'
run 0 '03 fifo'
expect_tree '3 fifo' fifo
expect_link '3 fifo' fifo
finish

# Existing destinations.
begin 'A regular-file destination is not overwritten'
make_file '03 a.txt' '3 a.txt'
exists_error '03 a.txt' '3 a.txt'
run 17 '03 a.txt'
expect_tree '03 a.txt' '3 a.txt'
expect_file '03 a.txt'
expect_file '3 a.txt'
finish

begin 'A symlink destination is replaced and its target kept'
make_file '03 a.txt' target.txt
make_link target.txt '3 a.txt'
run 0 '03 a.txt'
expect_tree '3 a.txt' target.txt
expect_file '3 a.txt' '03 a.txt'
expect_file target.txt
finish

begin 'A broken symlink destination is replaced'
make_file '03 a.txt'
make_link missing-target '3 a.txt'
run 0 '03 a.txt'
expect_tree '3 a.txt'
expect_file '3 a.txt' '03 a.txt'
finish

begin 'A destination symlink to a directory is replaced'
make_dir realdir
make_file '03 a.txt'
make_link realdir '3 a.txt'
run 0 '03 a.txt'
expect_tree '3 a.txt' realdir
expect_file '3 a.txt' '03 a.txt'
finish

begin 'A directory destination is refused'
make_file '03 a.txt'
make_dir '3 a.txt'
expect_error 'Cannot rename "03 a.txt" to "3 a.txt": Destination is neither a regular file nor a symbolic link.'
run 1 '03 a.txt'
expect_tree '03 a.txt' '3 a.txt'
expect_file '03 a.txt'
finish

begin 'A FIFO destination is refused'
make_file '03 a.txt'
make_fifo '3 a.txt'
expect_error 'Cannot rename "03 a.txt" to "3 a.txt": Destination is neither a regular file nor a symbolic link.'
run 1 '03 a.txt'
expect_tree '03 a.txt' '3 a.txt'
expect_file '03 a.txt'
finish

# Source types and inspection errors.
begin 'A numbered directory argument is an error'
make_dir '03 dir'
expect_error 'Cannot process "03 dir": Is a directory.'
run 21 '03 dir'
expect_tree '03 dir'
finish

begin 'A directory is rejected before number matching'
make_dir sub
expect_error 'Cannot process "sub": Is a directory.'
run 21 sub
expect_tree sub
finish

begin 'A FIFO is skipped as an unsupported type'
make_fifo '03 fifo'
unsupported '03 fifo'
run 0 '03 fifo'
expect_tree '03 fifo'
finish

begin 'A missing file is an error'
expect_error 'Cannot inspect source "03 missing.txt": No such file or directory.'
run 2 '03 missing.txt'
expect_tree
finish

begin 'A lone hyphen is a missing filename'
make_file '03 a.txt'
expect_error 'Cannot inspect source "-": No such file or directory.'
run 2 -
expect_tree '03 a.txt'
expect_file '03 a.txt'
finish

begin 'A lone hyphen after -- is a missing filename'
expect_error 'Cannot inspect source "-": No such file or directory.'
run 2 -- -
expect_tree
finish

begin 'A missing parent directory is a resolution error'
expect_error 'Cannot resolve parent directory of "nodir/03 a.txt": No such file or directory.'
run 2 'nodir/03 a.txt'
expect_tree
finish

begin 'A regular file used as a directory component'
make_file file.txt
expect_error 'Cannot resolve parent directory of "file.txt/x/03 a.txt": A directory component is not a directory.'
run 20 'file.txt/x/03 a.txt'
expect_tree file.txt
expect_file file.txt
finish

begin 'A resolution error prevents every rename'
make_file '03 a.txt'
expect_error 'Cannot resolve parent directory of "nodir/04 b.txt": No such file or directory.'
run 2 '03 a.txt' 'nodir/04 b.txt'
expect_tree '03 a.txt'
expect_file '03 a.txt'
finish

begin 'The first resolution error in input order is reported'
make_file '03 a.txt'
expect_error 'Cannot resolve parent directory of "zz/03 a.txt": No such file or directory.'
run 2 'zz/03 a.txt' 'aa/03 a.txt' '03 a.txt'
expect_tree '03 a.txt'
expect_file '03 a.txt'
finish

if [ "$root_user" -eq 1 ]; then
	skip 'An unsearchable parent directory denies inspection' \
		'running as root'
	skip 'A read-only directory denies the rename' 'running as root'
else
	begin 'An unsearchable parent directory denies inspection'
	make_dir locked
	make_file 'locked/03 a.txt'
	chmod 000 "$case_dir/locked"
	expect_error 'Cannot inspect source "locked/03 a.txt": Permission denied.'
	run 13 'locked/03 a.txt'
	chmod 700 "$case_dir/locked"
	expect_tree locked 'locked/03 a.txt'
	expect_file 'locked/03 a.txt'
	finish

	begin 'A read-only directory denies the rename'
	make_dir ro
	make_file 'ro/03 a.txt'
	chmod 500 "$case_dir/ro"
	expect_error 'Cannot rename "ro/03 a.txt" to "ro/3 a.txt": Permission denied.'
	run 13 'ro/03 a.txt'
	chmod 700 "$case_dir/ro"
	expect_tree ro 'ro/03 a.txt'
	expect_file 'ro/03 a.txt'
	finish
fi

# First error and warning status.
begin 'The first error stops later entries; earlier renames stay'
make_file '01 a.txt' '03 c.txt'
expect_error 'Cannot inspect source "02 b.txt": No such file or directory.'
run 2 '03 c.txt' '02 b.txt' '01 a.txt'
expect_tree '1 a.txt' '03 c.txt'
expect_file '1 a.txt' '01 a.txt'
expect_file '03 c.txt'
finish

begin 'Warnings before an error are kept'
make_file '1 a.txt' '3x'
make_dir '2 b'
canonical '1 a.txt'
expect_error 'Cannot process "2 b": Is a directory.'
run 21 '3x' '2 b' '1 a.txt'
expect_tree '1 a.txt' '2 b' '3x'
expect_file '1 a.txt'
expect_file '3x'
finish

begin 'Warnings do not change a successful status'
make_file '03 a.txt' '3 b.txt' notes.txt
make_fifo '04 f'
unsupported '04 f'
canonical '3 b.txt'
no_match notes.txt
run 0 notes.txt '3 b.txt' '04 f' '03 a.txt'
expect_tree '04 f' '3 a.txt' '3 b.txt' notes.txt
expect_file '3 a.txt' '03 a.txt'
expect_file '3 b.txt'
expect_file notes.txt
finish

begin 'Several files are renamed in one invocation'
make_dir sub
make_file '01 a.txt' "${fw2}b.txt" 'sub/(3) c.txt'
run 0 'sub/(3) c.txt' "${fw2}b.txt" '01 a.txt'
expect_tree '1 a.txt' '2 b.txt' sub 'sub/3 c.txt'
expect_file '1 a.txt' '01 a.txt'
expect_file '2 b.txt' "${fw2}b.txt"
expect_file 'sub/3 c.txt' 'sub/(3) c.txt'
finish

# Pathname encoding.
invalid_case()
{
	begin "$1"
	make_file "$2"
	expect_error "Invalid UTF-8 in pathname \"$3\"."
	run 42 "$2"
	expect_tree "$2"
	expect_file "$2"
	finish
}
invalid_case 'An invalid byte is escaped' \
	"$(printf '03 \377.txt')" '03 \xFF.txt'
invalid_case 'A stray continuation byte is escaped' \
	"$(printf '03 \200.txt')" '03 \x80.txt'
invalid_case 'A truncated sequence is escaped per byte' \
	"$(printf '03 \343\201.txt')" '03 \xE3\x81.txt'
invalid_case 'An overlong encoding is escaped per byte' \
	"$(printf '03 \300\257.txt')" '03 \xC0\xAF.txt'
invalid_case 'An encoded surrogate is escaped per byte' \
	"$(printf '03 \355\240\200.txt')" '03 \xED\xA0\x80.txt'
invalid_case 'A code point above U+10FFFF is escaped per byte' \
	"$(printf '03 \364\220\200\200.txt')" '03 \xF4\x90\x80\x80.txt'
invalid_case 'Invalid bytes and quotes are both escaped' \
	"$(printf '03 "\377".txt')" '03 \"\xFF\".txt'

begin 'An invalid pathname prevents renaming valid entries'
bad=$(printf '00 \377.txt')
make_file '01 a.txt' '02 b.txt' "$bad"
expect_error 'Invalid UTF-8 in pathname "00 \xFF.txt".'
run 42 '01 a.txt' '02 b.txt' "$bad"
expect_tree '01 a.txt' '02 b.txt' "$bad"
expect_file '01 a.txt'
expect_file '02 b.txt'
finish

begin 'The first invalid pathname in input order is reported'
bad_z=$(printf 'z\377')
bad_a=$(printf 'a\377')
make_file "$bad_z" "$bad_a"
expect_error 'Invalid UTF-8 in pathname "z\xFF".'
run 42 "$bad_z" "$bad_a"
expect_tree "$bad_z" "$bad_a"
finish

begin 'An invalid directory part is not resolved'
expect_error 'Invalid UTF-8 in pathname "\xFFdir/03 a.txt".'
run 42 "$(printf '\377dir/03 a.txt')"
expect_tree
finish

# Quoting and escaping in diagnostics.
no_match_case 'A double quote is escaped' 'a"b.txt' 'a\"b.txt'
no_match_case 'A backslash is escaped' 'a\b.txt' 'a\\b.txt'
no_match_case 'A backslash before n is not a newline' \
	'notes\next.txt' 'notes\\next.txt'
no_match_case 'A tab is escaped' "$(printf 'a\tb.txt')" 'a\tb.txt'
no_match_case 'A carriage return is escaped' \
	"$(printf 'a\rb.txt')" 'a\rb.txt'
no_match_case 'A line feed is escaped' \
	"$(printf 'notes\nnext.txt')" 'notes\nnext.txt'
no_match_case 'U+0001 is escaped in hexadecimal' \
	"$(printf 'a\001b.txt')" 'a\x01b.txt'
no_match_case 'Escape is escaped in hexadecimal' \
	"$(printf 'a\033[31mb.txt')" 'a\x1B[31mb.txt'
no_match_case 'DEL is escaped in hexadecimal' \
	"$(printf 'a\177b.txt')" 'a\x7Fb.txt'
no_match_case 'U+0085 NEXT LINE is escaped' \
	"a${nel}b.txt" 'a\u{85}b.txt'
no_match_case 'U+200B ZERO WIDTH SPACE is escaped' \
	"a${zwsp}b.txt" 'a\u{200B}b.txt'
no_match_case 'U+00AD SOFT HYPHEN is escaped' \
	"a${shy}b.txt" 'a\u{AD}b.txt'
no_match_case 'U+FEFF is escaped' "a${bom}b.txt" 'a\u{FEFF}b.txt'
no_match_case 'U+2028 LINE SEPARATOR is escaped' \
	"a${line_sep}b.txt" 'a\u{2028}b.txt'
no_match_case 'U+2029 PARAGRAPH SEPARATOR is escaped' \
	"a${para_sep}b.txt" 'a\u{2029}b.txt'
no_match_case 'Ordinary non-ASCII text is kept' "$kana_note.txt"

begin 'Both rename fields are escaped'
make_file '03 "q".txt' '3 "q".txt'
exists_error '03 \"q\".txt' '3 \"q\".txt'
run 17 '03 "q".txt'
expect_tree '03 "q".txt' '3 "q".txt'
expect_file '03 "q".txt'
expect_file '3 "q".txt'
finish

nl_name=$(printf '03 a\nb.txt')
nl_dest=$(printf '3 a\nb.txt')
begin 'A name containing a line feed is renamed'
make_file "$nl_name"
run 0 "$nl_name"
expect_tree "$nl_dest"
expect_file "$nl_dest" "$nl_name"
finish

# Entry-list limit.
set --
i=0
while [ "$i" -lt 1024 ]; do
	set -- "$@" '03 a.txt'
	i=$((i + 1))
done

begin '1024 positional entries are accepted'
make_file '03 a.txt'
run 0 "$@"
expect_tree '3 a.txt'
expect_file '3 a.txt' '03 a.txt'
finish

begin '1025 positional entries exceed the limit'
make_file '03 a.txt'
expect_error 'Entry list exceeds the limit of 1024 entries.'
run 7 "$@" '03 a.txt'
expect_tree '03 a.txt'
expect_file '03 a.txt'
finish

begin 'The entry limit precedes encoding validation'
make_file '03 a.txt'
expect_error 'Entry list exceeds the limit of 1024 entries.'
run 7 "$(printf '\377')" "$@"
expect_tree '03 a.txt'
expect_file '03 a.txt'
finish

begin 'The entry limit precedes parent resolution'
make_file '03 a.txt'
expect_error 'Entry list exceeds the limit of 1024 entries.'
run 7 'nodir/03 a.txt' "$@"
expect_tree '03 a.txt'
expect_file '03 a.txt'
finish
set --

# Option prefix boundaries.
begin 'A hyphen-led name after -- has no number'
make_file '-3 x'
no_match '-3 x'
run 0 -- '-3 x'
expect_tree '-3 x'
expect_file '-3 x'
finish

begin 'A remainder starting with a hyphen after --'
make_file '03 -x'
run 0 -- '03 -x'
expect_tree '3 -x'
expect_file '3 -x' '03 -x'
finish

begin 'A help-looking name after -- is a filename'
make_file --help
no_match --help
run 0 -- --help
expect_tree --help
expect_file --help
finish

begin 'A second -- is a filename'
make_file --
no_match --
run 0 -- --
expect_tree --
expect_file --
finish

begin 'An option-looking name after a filename is a filename'
make_file '03 a.txt' -x
no_match -x
run 0 '03 a.txt' -x
expect_tree '3 a.txt' -x
expect_file '3 a.txt' '03 a.txt'
expect_file -x
finish

begin 'A missing option-looking name stops before a later rename'
make_file '03 a.txt'
expect_error 'Cannot inspect source "--bogus": No such file or directory.'
run 2 '03 a.txt' --bogus
expect_tree '03 a.txt'
expect_file '03 a.txt'
finish

begin 'A later -- is a missing filename'
make_file '03 a.txt'
expect_error 'Cannot inspect source "--": No such file or directory.'
run 2 '03 a.txt' --
expect_tree '03 a.txt'
expect_file '03 a.txt'
finish

# Keep-going is accepted; entry-error continuation is outside this suite.
for option in -k --keep-going; do
	begin "$option is accepted with a positional file"
	make_file '03 a.txt'
	run 0 "$option" '03 a.txt'
	expect_tree '3 a.txt'
	expect_file '3 a.txt' '03 a.txt'
	finish
done
begin '-k before -- is accepted'
make_file '03 a.txt'
run 0 -k -- '03 a.txt'
expect_tree '3 a.txt'
expect_file '3 a.txt' '03 a.txt'
finish
# Verbose positional output, including repetition and short clusters.
for option in -v --verbose -vv -kv -vk -kvv; do
	begin "$option prints one completed positional rename"
	make_file '03 a.txt'
	expect_rename '03 a.txt' '3 a.txt'
	run 0 "$option" '03 a.txt'
	expect_tree '3 a.txt'
	expect_file '3 a.txt' '03 a.txt'
	finish
done

begin 'Repeated short and long verbose flags print only one line'
make_file '03 a.txt'
expect_rename '03 a.txt' '3 a.txt'
run 0 -v --verbose -v --verbose '03 a.txt'
expect_tree '3 a.txt'
expect_file '3 a.txt' '03 a.txt'
finish

begin 'Verbose before -- still renames a positional file'
make_file '03 -x'
expect_rename '03 -x' '3 -x'
run 0 --verbose -- '03 -x'
expect_tree '3 -x'
expect_file '3 -x' '03 -x'
finish

for option in -v --verbose; do
	begin "$option after -- is a filename, not a verbose request"
	make_file '03 a.txt' "$option"
	no_match "$option"
	run 0 -- '03 a.txt' "$option"
	expect_tree '3 a.txt' "$option"
	expect_file '3 a.txt' '03 a.txt'
	expect_file "$option"
	finish

	begin "$option after the first filename does not enable output"
	make_file '03 a.txt' "$option"
	no_match "$option"
	run 0 '03 a.txt' "$option"
	expect_tree '3 a.txt' "$option"
	expect_file '3 a.txt' '03 a.txt'
	expect_file "$option"
	finish
done

begin 'Verbose mode does not resume option parsing after a filename'
make_file '03 a.txt' --verbose
no_match --verbose
expect_rename '03 a.txt' '3 a.txt'
run 0 -v '03 a.txt' --verbose
expect_tree '3 a.txt' --verbose
expect_file '3 a.txt' '03 a.txt'
expect_file --verbose
finish

for spelling in 'sub/03 a.txt' './sub/03 a.txt' \
	'sub/../sub/03 a.txt' 'sub//03 a.txt' absolute; do
	begin "Verbose output preserves directory spelling: $spelling"
	make_dir sub
	make_file 'sub/03 a.txt'
	if [ "$spelling" = absolute ]; then
		spelling="$case_dir/sub/03 a.txt"
	fi
	expect_rename "$spelling" "${spelling%/*}/3 a.txt"
	run 0 -v "$spelling"
	expect_tree sub 'sub/3 a.txt'
	expect_file 'sub/3 a.txt' 'sub/03 a.txt'
	finish
done

for first in './sub/03 a.txt' 'sub//03 a.txt'; do
	begin "Verbose deduplication retains the first spelling: $first"
	make_dir sub
	make_file 'sub/03 a.txt'
	expect_rename "$first" "${first%/*}/3 a.txt"
	run 0 -v "$first" 'sub/03 a.txt' "$case_dir/sub/03 a.txt"
	expect_tree sub 'sub/3 a.txt'
	expect_file 'sub/3 a.txt' 'sub/03 a.txt'
	finish
done

begin 'Verbose deduplication keeps a directory symlink spelling'
make_dir real
make_link real link
make_file 'real/03 a.txt'
expect_rename 'link/03 a.txt' 'link/3 a.txt'
run 0 -v 'link/03 a.txt' 'real/03 a.txt'
expect_tree real link 'real/3 a.txt'
expect_file 'real/3 a.txt' 'real/03 a.txt'
expect_link link real
finish

begin 'Verbose lines follow resolved byte order, not input spelling'
make_dir B a
make_file 'B/03 z.txt' 'a/01 x.txt' "${fw2}b.txt"
expect_rename 'B/03 z.txt' 'B/3 z.txt'
expect_rename './a/01 x.txt' './a/1 x.txt'
expect_rename "${fw2}b.txt" '2 b.txt'
run_locale=en_US.UTF-8
run 0 -v "${fw2}b.txt" './a/01 x.txt' 'B/03 z.txt'
expect_tree B a 'B/3 z.txt' 'a/1 x.txt' '2 b.txt'
expect_file 'B/3 z.txt' 'B/03 z.txt'
expect_file 'a/1 x.txt' 'a/01 x.txt'
expect_file '2 b.txt' "${fw2}b.txt"
finish

begin 'Verbose skips warn on stderr without rename lines'
make_file '01 a.txt' '3 b.txt' notes.txt
make_fifo '02 fifo'
unsupported '02 fifo'
canonical '3 b.txt'
no_match notes.txt
expect_rename '01 a.txt' '1 a.txt'
run 0 -v notes.txt '3 b.txt' '02 fifo' '01 a.txt'
expect_tree '1 a.txt' '02 fifo' '3 b.txt' notes.txt
expect_file '1 a.txt' '01 a.txt'
expect_file '3 b.txt'
expect_file notes.txt
finish

begin 'Verbose output reports a renamed symbolic link'
make_file target.txt
make_link target.txt '03 link.txt'
expect_rename '03 link.txt' '3 link.txt'
run 0 -v '03 link.txt'
expect_tree target.txt '3 link.txt'
expect_file target.txt
expect_link '3 link.txt' target.txt
finish

begin 'Verbose mode prints no stdout when every entry is skipped'
make_file '3 b.txt' notes.txt
make_fifo '02 fifo'
unsupported '02 fifo'
canonical '3 b.txt'
no_match notes.txt
run 0 --verbose notes.txt '3 b.txt' '02 fifo'
expect_tree '02 fifo' '3 b.txt' notes.txt
expect_file '3 b.txt'
expect_file notes.txt
finish

begin 'Verbose output does not claim a refused rename succeeded'
make_file '01 a.txt' '02 b.txt' '2 b.txt' '03 c.txt'
expect_rename '01 a.txt' '1 a.txt'
exists_error '02 b.txt' '2 b.txt'
run 17 -v '03 c.txt' '02 b.txt' '01 a.txt'
expect_tree '1 a.txt' '02 b.txt' '2 b.txt' '03 c.txt'
expect_file '1 a.txt' '01 a.txt'
expect_file '02 b.txt'
expect_file '2 b.txt'
expect_file '03 c.txt'
finish

begin 'Verbose inspection errors leave completed renames in place'
make_file '01 a.txt' '03 c.txt'
expect_rename '01 a.txt' '1 a.txt'
expect_error 'Cannot inspect source "02 missing.txt": No such file or directory.'
run 2 -v '03 c.txt' '02 missing.txt' '01 a.txt'
expect_tree '1 a.txt' '03 c.txt'
expect_file '1 a.txt' '01 a.txt'
expect_file '03 c.txt'
finish

begin 'Verbose resolution errors produce no success lines'
make_file '01 a.txt'
expect_error 'Cannot resolve parent directory of "nodir/02 b.txt": No such file or directory.'
run 2 -v '01 a.txt' 'nodir/02 b.txt'
expect_tree '01 a.txt'
expect_file '01 a.txt'
finish

begin 'Verbose invalid UTF-8 produces no success lines'
make_file '01 a.txt'
expect_error 'Invalid UTF-8 in pathname "02 \xFF.txt".'
run 42 -v '01 a.txt' "$(printf '02 \377.txt')"
expect_tree '01 a.txt'
expect_file '01 a.txt'
finish

# Verify the same escaping contract in both success fields.  Remainders
# are preceded by x so that control characters are not number separators.
verbose_escape_case()
{
	begin "Verbose escaping: $1"
	make_file "03 x$2.txt"
	expect_rename "03 x$3.txt" "3 x$3.txt"
	run 0 -v "03 x$2.txt"
	expect_tree "3 x$2.txt"
	expect_file "3 x$2.txt" "03 x$2.txt"
	finish
}
verbose_escape_case 'double quote' '"' '\"'
verbose_escape_case 'backslash' "\\" "\\\\"
verbose_escape_case 'literal backslash and n' '\n' '\\n'
verbose_escape_case tab "$(printf '\011')" "$(printf '\134t')"
verbose_escape_case 'carriage return' "$(printf '\r')" '\r'
verbose_escape_case 'line feed' "$(printf '\n_')" '\n_'
verbose_escape_case U+0001 "$(printf '\001')" '\x01'
verbose_escape_case escape "$(printf '\033')" '\x1B'
verbose_escape_case DEL "$(printf '\177')" '\x7F'
verbose_escape_case U+0085 "$nel" '\u{85}'
verbose_escape_case U+200B "$zwsp" '\u{200B}'
verbose_escape_case U+00AD "$shy" '\u{AD}'
verbose_escape_case U+FEFF "$bom" '\u{FEFF}'
verbose_escape_case U+2028 "$line_sep" '\u{2028}'
verbose_escape_case U+2029 "$para_sep" '\u{2029}'
verbose_escape_case 'ordinary Unicode' "$kana_note" "$kana_note"

# Dry-run: preview without renaming, using rename: prefix.
dry_run_case()
{
	begin "$1"
	make_file "$2"
	printf 'rename: "%s" -> "%s"\n' "$2" "$3" >> "$work/expected-stdout"
	run 0 "$4" "$2"
	expect_tree "$2"
	expect_file "$2"
	finish
}
dry_run_case 'A -n preview leaves the file unchanged' '03.report.txt' '3 report.txt' -n
dry_run_case 'A --dry-run preview leaves the file unchanged' '03.report.txt' '3 report.txt' --dry-run
dry_run_case 'A -nv preview uses rename prefix' '03.report.txt' '3 report.txt' -nv
dry_run_case 'A --dry-run --verbose preview uses rename prefix' '03.report.txt' '3 report.txt' --dry-run --verbose

# Command-line syntax errors.
cli_case 'An unrecognised long option' 255 \
	'Unrecognised option "--bogus".' --bogus
cli_case 'An unrecognised long option before a filename' 255 \
	'Unrecognised option "--bogus".' --bogus '03 a.txt'
cli_case 'An abbreviated long option' 255 \
	'Unrecognised option "--keep".' --keep '03 a.txt'
cli_case 'An unrecognised short option' 255 \
	'Unrecognised short option "x" in "-x".' -x
cli_case 'An unrecognised short option in a cluster' 255 \
	'Unrecognised short option "x" in "-kx".' -kx '03 a.txt'
cli_case 'A missing -f value' 255 \
	'Short option "f" in "-f" requires a value.' -f
cli_case 'A missing -f value in a cluster' 255 \
	'Short option "f" in "-kf" requires a value.' -kf
cli_case 'A bare --file' 255 \
	'Option "--file" requires a value separated by "=".' --file
cli_case 'A bare --file does not consume the next argument' 255 \
	'Option "--file" requires a value separated by "=".' --file list
cli_case 'An empty --file= value' 255 \
	'Option "--file=" requires a non-empty value.' --file=
cli_case 'A value for --verbose' 255 \
	'Option "--verbose=1" does not take a value.' --verbose=1 '03 a.txt'
cli_case 'An empty value for --keep-going' 255 \
	'Option "--keep-going=" does not take a value.' \
	--keep-going= '03 a.txt'
cli_case 'The first syntax error wins: short option' 255 \
	'Unrecognised short option "x" in "-x".' -x --bogus
cli_case 'The first syntax error wins: long option' 255 \
	'Unrecognised option "--bogus".' --bogus -x
cli_case 'A syntax error beats a repeated list file' 255 \
	'Unrecognised option "--bogus".' -f a -f b --bogus
cli_case 'A syntax error beats mixed selection modes' 255 \
	'Unrecognised short option "x" in "-x".' -f list -x '03 a.txt'
cli_case 'A syntax error beats a missing selection' 255 \
	'Option "--file=" requires a non-empty value.' -v --file=

# Selection errors.
cli_case 'A repeated -f option' 22 \
	'Option "-f" or "--file" may be given only once.' -f a -f b
cli_case 'A repeated mixed -f and --file option' 22 \
	'Option "-f" or "--file" may be given only once.' -fa --file=b
cli_case 'A repeated --file option' 22 \
	'Option "-f" or "--file" may be given only once.' \
	--file=a --file=b
cli_case 'A list file with a positional filename' 22 \
	'Cannot combine positional filenames with "-f" or "--file".' \
	-f list '03 a.txt'
cli_case 'A --file list with a positional filename' 22 \
	'Cannot combine positional filenames with "-f" or "--file".' \
	--file=list '03 a.txt'
cli_case 'A list file with -- and a filename' 22 \
	'Cannot combine positional filenames with "-f" or "--file".' \
	-f list -- '03 a.txt'
cli_case 'A repeated list file beats mixed selection modes' 22 \
	'Option "-f" or "--file" may be given only once.' \
	-f a -f b '03 a.txt'
for arguments in -- -k -v --keep-going --verbose '-k -v' '-kv --'; do
	# Word splitting of the fixed arguments is intended here.
	cli_case "No input selection after $arguments" 22 \
		'No filenames or filename list specified.' $arguments
done

# A reader opens the FIFO only long enough to connect the writer.  Wait
# for it to exit before invoking the program, leaving no reader and no
# scheduling race, external timeout, or non-POSIX pipefail requirement.
for option in -v -kv --verbose; do
	begin "$option treats a broken stdout pipe as fatal status 32"
	make_file '01 a.txt' '02 b.txt'
	expect_output_failure 'Broken pipe'
	mkfifo "$work/closed-pipe"
	(exec 3< "$work/closed-pipe") &
	reader=$!
	exec 3> "$work/closed-pipe"
	wait "$reader" || fail 'Cannot prepare broken-pipe reader'
	stdout_pipe=1
	run 32 "$option" '02 b.txt' '01 a.txt'
	exec 3>&-
	rm "$work/closed-pipe"
	expect_tree '1 a.txt' '02 b.txt'
	expect_file '1 a.txt' '01 a.txt'
	expect_file '02 b.txt'
	finish
done

# Output failures, where a full device is available.
if [ -c /dev/full ] && ! (printf x > /dev/full) 2>/dev/null; then
	for option in -v -kv --verbose; do
		begin "$option stops after a full stdout device, despite warnings"
		make_file 00 '01 a.txt' '02 b.txt'
		no_match 00
		expect_output_failure 'No space left on device'
		stdout_target=/dev/full
		run 28 "$option" '02 b.txt' '01 a.txt' 00
		expect_tree 00 '1 a.txt' '02 b.txt'
		expect_file 00
		expect_file '1 a.txt' '01 a.txt'
		expect_file '02 b.txt'
		finish
	done

	begin 'Long keep-going cannot continue after a stdout failure'
	make_file '01 a.txt' '02 b.txt'
	expect_output_failure 'No space left on device'
	stdout_target=/dev/full
	run 28 --keep-going --verbose '02 b.txt' '01 a.txt'
	expect_tree '1 a.txt' '02 b.txt'
	expect_file '1 a.txt' '01 a.txt'
	expect_file '02 b.txt'
	finish

	begin 'A failed stdout diagnostic keeps the original broken-pipe status'
	make_file '01 a.txt' '02 b.txt'
	mkfifo "$work/closed-pipe"
	(exec 3< "$work/closed-pipe") &
	reader=$!
	exec 3> "$work/closed-pipe"
	wait "$reader" || fail 'Cannot prepare broken-pipe reader'
	stdout_pipe=1
	stderr_target=/dev/full
	run 32 -kv '02 b.txt' '01 a.txt'
	exec 3>&-
	rm "$work/closed-pipe"
	expect_tree '1 a.txt' '02 b.txt'
	expect_file '1 a.txt' '01 a.txt'
	expect_file '02 b.txt'
	finish

	begin 'A warning written to a full device fails with status 28'
	make_file notes.txt
	stderr_target=/dev/full
	run 28 notes.txt
	expect_tree notes.txt
	finish

	begin 'A standard-error failure stops later renames'
	make_dir b
	make_file a.txt 'b/03 x.txt'
	stderr_target=/dev/full
	run 28 'b/03 x.txt' a.txt
	expect_tree a.txt b 'b/03 x.txt'
	expect_file 'b/03 x.txt'
	finish
else
	for option in -v -kv --verbose; do
		skip "$option stops after a full stdout device, despite warnings" \
			'no /dev/full'
	done
	skip 'Long keep-going cannot continue after a stdout failure' \
		'no /dev/full'
	skip 'A failed stdout diagnostic keeps the original broken-pipe status' \
		'no /dev/full'
	skip 'A warning written to a full device fails with status 28' \
		'no /dev/full'
	skip 'A standard-error failure stops later renames' 'no /dev/full'
fi

printf '1..%s\n' "$count"
printf '# %s cases; %s failed; %s skipped.\n' \
	"$count" "$failed" "$skipped"
[ "$failed" -eq 0 ]
