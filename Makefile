# This Makefile uses only POSIX make features.

CC =
CPPFLAGS =
CFLAGS = -O2
LDFLAGS =
LDLIBS =

SRC = src/leadnum.c src/license.c src/match.c src/posix.c src/text.c
HDR = src/fs.h src/match.h src/text.h src/version.h

help:
	@echo "Available targets:"
	@echo "  build          Build the executable."
	@echo "  test           Run all available tests."
	@echo "  test-integration (it)  Build and run the integration tests."
	@echo "  clean          Remove the executable."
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
