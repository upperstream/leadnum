/* See LICENSE.txt for licensing terms. */

#define _POSIX_C_SOURCE 200809L

#include <errno.h>
#include <signal.h>
#include <stdio.h>
#include <string.h>
#include <unistd.h>

#include "version.h"

extern const char *license;

static const char help[] =
	"Usage:\n"
	"leadnum [-k] [-v] [--] file ...\n"
	"leadnum [-k] [-v] -f list\n"
	"leadnum [-h] [-H] [-L] [-V]\n";

static const char *
information(int argc, char *argv[])
{
	int c, i, helprequested = argc == 1, licenserequested = 0;
	int versionrequested = 0;
	const char *arg;

	opterr = 0;
	for (i = 1; i < argc; i = optind) {
		arg = argv[i];
		if (arg[0] != '-' || !arg[1] || !strcmp(arg, "--"))
			break;
		if (arg[1] == '-') {
			if (!strcmp(arg, "--help"))
				helprequested = 1;
			else if (!strcmp(arg, "--version"))
				versionrequested = 1;
			else if (!strcmp(arg, "--license") ||
			    !strcmp(arg, "--licence"))
				licenserequested = 1;
			optind = i + 1;
			continue;
		}
		/* Scan only this cluster and a possible -f value, never
		 * letting getopt advance to or permute a positional token. */
		while (optind == i) {
			c = getopt(i + 1 + (i + 1 < argc), argv, ":f:hHkLvV");
			if (c == -1)
				break;
			if (c == 'h' || c == 'H')
				helprequested = 1;
			else if (c == 'V')
				versionrequested = 1;
			else if (c == 'L')
				licenserequested = 1;
		}
	}
	if (helprequested)
		return help;
	if (versionrequested)
		return "leadnum " LEADNUM_VERSION "\n";
	return licenserequested ? license : NULL;
}

static int
outputerror(const char *operation, int error)
{
	static const struct {
		int error;
		int status;
		const char *reason;
		const char *name;
	} causes[] = {
		{ EPERM, 1, "Operation not permitted", NULL },
		{ ENOENT, 2, "No such file or directory", NULL },
		{ EIO, 5, "Input/output failure", NULL },
		{ E2BIG, 7, "Argument list too long", NULL },
		{ ENOMEM, 12, "Memory allocation failed", NULL },
		{ EACCES, 13, "Permission denied", NULL },
		{ EEXIST, 17, "File exists", NULL },
		{ ENOTDIR, 20,
		  "A directory component is not a directory", NULL },
		{ EISDIR, 21, "Is a directory", NULL },
		{ EINVAL, 22, "Invalid argument", NULL },
		{ ENOSPC, 28, "No space left on device", NULL },
		{ EROFS, 30, "Read-only filesystem", NULL },
		{ EPIPE, 32, "Broken pipe", NULL },
		{ ENAMETOOLONG, 38,
		  "Pathname or component exceeds a platform limit", NULL },
		{ EILSEQ, 42, "Invalid pathname encoding", NULL },
		{ EBADF, 1, NULL, "EBADF" },
		{ EAGAIN, 1, NULL, "EAGAIN" },
		{ EFBIG, 1, NULL, "EFBIG" },
		{ EINTR, 1, NULL, "EINTR" },
		{ ENXIO, 1, NULL, "ENXIO" },
	};
	const char *reason = NULL, *name = NULL;
	char native[96];
	size_t i;
	int status = 1;

	for (i = 0; i < sizeof(causes) / sizeof(causes[0]); i++) {
		if (causes[i].error != error)
			continue;
		status = causes[i].status;
		reason = causes[i].reason;
		name = causes[i].name;
		break;
	}
	if (!reason) {
		if (name)
			snprintf(native, sizeof(native),
			    "Native error %s (errno %d)", name, error);
		else
			snprintf(native, sizeof(native),
			    "Native error (errno %d)", error);
		reason = native;
	}
	if (fprintf(stderr, "leadnum: ERROR: Cannot %s standard output: %s.\n",
	    operation, reason) < 0)
		return status;
	if (fflush(stderr) == EOF)
		return status;
	return status;
}

static int
printinfo(const char *text)
{
	if (fputs(text, stdout) == EOF)
		return outputerror("write", errno);
	if (fflush(stdout) == EOF)
		return outputerror("flush", errno);
	return 0;
}

int
main(int argc, char *argv[])
{
	const char *text;

#ifdef SIGPIPE
	signal(SIGPIPE, SIG_IGN);
#endif
	if ((text = information(argc, argv)))
		return printinfo(text);
	return 0;
}
