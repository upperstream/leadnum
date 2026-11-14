# Generate src/license.c from LICENSE.txt.
# Invoke as: awk -f tools/license.awk LICENSE.txt > src/license.c

BEGIN {
	print "/* This file is generated from LICENSE.txt.  Do not edit it. */"
	print ""
	print "const char *license ="
}

{
	gsub(/\\/, "\\\\")
	gsub(/"/, "\\\"")
	printf "\t\"%s\\n\"\n", $0
}

END {
	print ";"
}
