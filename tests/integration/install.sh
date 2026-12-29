#!/bin/sh
# See LICENSE.txt for licensing terms.
# Exercise the install target through make only.
set -eu
fail()
{
	printf '%s\n' "ERROR: $*" >&2
	exit 1
}
root=$(CDPATH='' cd -P "$(dirname "$0")/.." && pwd) || exit 1
root=$(CDPATH='' cd -P "$root/.." && pwd) || exit 1
makefile=$root/Makefile
[ -f "$makefile" ] || fail "Makefile not found: $makefile"
base=${TMPDIR:-$PWD}
work=$base/leadnum-install.$$
mkdir "$work" || fail "Cannot create test directory: $work"
trap 'rm -rf "$work"' 0
trap 'exit 1' HUP INT TERM
work=$(CDPATH='' cd -P "$work" && pwd) || exit 1
# Build first, then test install cases.
(cd "$root" && make build >/dev/null 2>&1) || fail "make build failed"
# Test 1: missing executable fails without creating directories.
install_dir=$work/missing
mkdir "$install_dir"
rm -f "$root/leadnum"
status=0
make -C "$root" install BINDIR="$install_dir/bin" \
	DATADIR="$install_dir/share" MANDIR="$install_dir/man" \
	DOCDIR="$install_dir/doc" 2>"$work/stderr" || status=$?
[ "$status" -ne 0 ] || fail "install succeeded without executable"
grep -q 'make build' "$work/stderr" || fail "diagnostic does not say make build"
[ ! -d "$install_dir/bin" ] || fail "install created bindir"
(cd "$root" && make build >/dev/null 2>&1) || fail "rebuild after test 1 failed"
# Test 2: PREFIX override with derived defaults.
prefix=$work/prefix
make -C "$root" install PREFIX="$prefix" || fail "install PREFIX failed"
[ -x "$prefix/bin/leadnum" ] || fail "executable not installed"
[ -f "$prefix/share/man/man1/leadnum.1" ] || fail "manual not installed"
# Test 3: DATADIR override with default MANDIR and DOCDIR.
# BINDIR follows PREFIX, not DATADIR.
data=$work/data
prefix2=$work/prefix2
make -C "$root" install PREFIX="$prefix2" DATADIR="$data" || fail "install DATADIR failed"
[ -x "$prefix2/bin/leadnum" ] || fail "BINDIR did not follow PREFIX"
[ -f "$data/man/man1/leadnum.1" ] || fail "manual not under DATADIR"
[ -f "$data/doc/leadnum/README.md" ] || fail "README not under DATADIR"
# Test 4: independent overrides.
bindir=$work/bindir
mandir=$work/mandir
docdir=$work/docdir
make -C "$root" install BINDIR="$bindir" MANDIR="$mandir" DOCDIR="$docdir" || fail "independent overrides failed"
[ -x "$bindir/leadnum" ] || fail "executable not in BINDIR"
[ -f "$mandir/man1/leadnum.1" ] || fail "manual not in MANDIR"
[ -f "$docdir/diagnostics.md" ] || fail "diagnostics not flat in DOCDIR"
[ -f "$docdir/README.md" ] || fail "README not in DOCDIR"
[ -f "$docdir/LICENSE.txt" ] || fail "LICENSE not in DOCDIR"
cmp -s "$root/docs/diagnostics.md" "$docdir/diagnostics.md" || fail "diagnostics content differs"
cmp -s "$root/docs/syntax.md" "$docdir/syntax.md" || fail "syntax content differs"
cmp -s "$root/README.md" "$docdir/README.md" || fail "README content differs"
# Test 5: DESTDIR set skips database update.
dest=$work/stage
make -C "$root" install DESTDIR="$dest" BINDIR=/usr/local/bin MANDIR=/usr/local/share/man DOCDIR=/usr/local/share/doc/leadnum || fail "DESTDIR install failed"
[ -x "$dest/usr/local/bin/leadnum" ] || fail "staged executable missing"
# Test 6: database update runs after manual install (stub mandb).
stub=$work/stub
mkdir "$stub"
printf '#!/bin/sh\nprintf "%%s\\n" "$@" >> %s\n' "$work/mandb.log" > "$stub/mandb"
chmod +x "$stub/mandb"
PATH="$stub:$PATH" make -C "$root" install BINDIR="$bindir" MANDIR="$mandir" DOCDIR="$docdir" || fail "db update install failed"
[ -f "$work/mandb.log" ] || fail "database update did not run"
printf 'ok\n'
