# Generate src/version.h from VERSION.
# Invoke as: LC_ALL=C awk -f tools/version.awk VERSION

BEGIN {
	for (i = 128; i < 256; i++)
		byte[sprintf("%c", i)] = i
}

{
	if (NR == 1)
		version = $0
}

END {
	if (NR != 1 || !length(version) || version ~ /[[:cntrl:]]/) {
		print "VERSION must contain one non-empty line without control bytes." \
		    | "cat >&2"
		close("cat >&2")
		exit 1
	}
	print "/* This file is generated from VERSION.  Do not edit it. */"
	printf "#define LEADNUM_VERSION \""
	for (i = 1; i <= length(version); i++) {
		c = substr(version, i, 1)
		if (c == "\\" || c == "\"" || c == "?")
			printf "\\%s", c
		else if (c in byte)
			printf "\\%03o", byte[c]
		else
			printf "%s", c
	}
	print "\""
}
