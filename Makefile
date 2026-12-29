# This Makefile uses only POSIX make features.

CC =
CPPFLAGS =
CFLAGS = -O2
LDFLAGS =
LDLIBS =

SRC = src/leadnum.c src/license.c src/match.c src/posix.c src/text.c
HDR = src/fs.h src/match.h src/text.h src/version.h

# Installation locations.  Command-line assignments override these
# defaults; derived defaults follow the selected PREFIX or DATADIR.
PREFIX = /usr/local
BINDIR = $(PREFIX)/bin
DATADIR = $(PREFIX)/share
MANDIR = $(DATADIR)/man
DOCDIR = $(DATADIR)/doc/leadnum
DESTDIR =

help:
	@echo "Available targets:"
	@echo "  build          Build the executable."
	@echo "  test           Run all available tests."
	@echo "  test-integration (it)  Build and run the integration tests."
	@echo "  clean          Remove the executable."
	@echo "  install        Install into PREFIX (default /usr/local)."
	@echo "  src/license.c  Generate C source for the licensing text."
	@echo "  src/version.h  Generate the embedded version header."

build: leadnum

# Add test-unit to the prerequisites when the unit-test suite exists.
test: test-integration

test-integration: build
	status=0; \
	sh tests/integration/license.sh ./leadnum || status=1; \
	sh tests/integration/help.sh ./leadnum || status=1; \
	sh tests/integration/version.sh ./leadnum || status=1; \
	sh tests/integration/rename.sh ./leadnum || status=1; \
	sh tests/integration/install.sh || status=1; \
	exit $$status

it: test-integration

leadnum: $(SRC) $(HDR) VERSION tools/version.awk
	compiler='$(CC)'; \
	case "$$(uname -s)" in \
	Linux) : "$${compiler:=musl-gcc}"; linkflags=-static ;; \
	Darwin) : "$${compiler:=cc}"; linkflags= ;; \
	*) : "$${compiler:=cc}"; linkflags=-static ;; \
	esac; \
	$$compiler $(CPPFLAGS) $(CFLAGS) -std=c17 $(LDFLAGS) \
	    -o $@ $(SRC) $(LDLIBS) $$linkflags

install:
	# Check before creating installation directories, copying
	# artifacts, or updating the manual-page database.
	executable=leadnum; \
	if [ -f leadnum.exe ]; then executable=leadnum.exe; fi; \
	if [ ! -f "$$executable" ]; then \
	    printf 'install: %s not found; run make build first\n' \
	        "$$executable" >&2; \
	    exit 1; \
	fi; \
	for source in $(SRC) $(HDR) VERSION tools/version.awk \
	    tools/license.awk Makefile; do \
	    if [ "$$executable" -ot "$$source" ]; then \
	        printf 'install: %s is out of date; run make build first\n' \
	            "$$executable" >&2; \
	        exit 1; \
	    fi; \
	done; \
	mkdir -p "$(DESTDIR)$(BINDIR)" "$(DESTDIR)$(MANDIR)/man1" \
	    "$(DESTDIR)$(DOCDIR)"; \
	chmod 755 "$(DESTDIR)$(BINDIR)" "$(DESTDIR)$(MANDIR)/man1" \
	    "$(DESTDIR)$(DOCDIR)" 2>/dev/null || :; \
	cp -p "$$executable" "$(DESTDIR)$(BINDIR)/$$executable"; \
	chmod 755 "$(DESTDIR)$(BINDIR)/$$executable"; \
	if command -v strip >/dev/null 2>&1; then \
	    strip "$(DESTDIR)$(BINDIR)/$$executable" || \
	        printf 'install: warning: strip failed for %s\n' \
	            "$(DESTDIR)$(BINDIR)/$$executable" >&2; \
	fi; \
	cp -p man/man1/leadnum.1 "$(DESTDIR)$(MANDIR)/man1/leadnum.1"; \
	chmod 644 "$(DESTDIR)$(MANDIR)/man1/leadnum.1"; \
	cp -p README.md LICENSE.txt "$(DESTDIR)$(DOCDIR)/"; \
	chmod 644 "$(DESTDIR)$(DOCDIR)/README.md" \
	    "$(DESTDIR)$(DOCDIR)/LICENSE.txt"; \
	for doc in docs/*.md; do \
	    cp -p "$$doc" "$(DESTDIR)$(DOCDIR)/"; \
	done; \
	chmod 644 "$(DESTDIR)$(DOCDIR)/"*.md; \
	if [ -f man/leadnum.1.txt ]; then \
	    cp -p man/leadnum.1.txt "$(DESTDIR)$(DOCDIR)/"; \
	    chmod 644 "$(DESTDIR)$(DOCDIR)/leadnum.1.txt"; \
	fi; \
	if [ -z "$(DESTDIR)" ]; then \
	    sh tools/mandbwrapper.sh "$(MANDIR)/man1"; \
	fi

clean:
	rm -f leadnum leadnum.exe

src/license.c: LICENSE.txt tools/license.awk
	mkdir -p src
	awk -f tools/license.awk LICENSE.txt > src/license.c

src/version.h: VERSION tools/version.awk
	mkdir -p src
	tmp=$@.$$$$.tmp; \
	trap 'rm -f "$$tmp"' 0; \
	trap 'exit 1' HUP INT TERM; \
	LC_ALL=C awk -f tools/version.awk VERSION > "$$tmp" && \
	    mv "$$tmp" $@
