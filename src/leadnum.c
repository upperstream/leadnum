/* See LICENSE.txt for licensing terms. */

#define _POSIX_C_SOURCE 200809L

#include <errno.h>
#include <signal.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>

#include "fs.h"
#include "match.h"
#include "text.h"
#include "version.h"

#define LEN(a) (sizeof(a) / sizeof((a)[0]))
#define MAX_ENTRIES 1024

enum {
	CLI_NONE,
	CLI_LONG,
	CLI_SHORT,
	CLI_VALUE,
	CLI_DELIMITER,
	CLI_EMPTY,
	CLI_EXTRA,
};

struct options {
	int help;
	int version;
	int license;
	int verbose;
	int dry_run;
	int files;
	int error;
	const char *argument;
	const char *flag;
	size_t flag_len;
};

struct entry {
	const char *arg;	/* supplied spelling */
	const char *base;	/* final component of arg */
	char *path;		/* resolved absolute pathname */
	size_t base_offset;	/* final component of path */
	size_t index;
};

extern const char *license;

static const char help[] =
	"Usage:\n"
	"leadnum [-k] [-n] [-v] [--] file ...\n"
	"leadnum [-k] [-n] [-v] -f list\n"
	"leadnum [-h] [-H] [-L] [-V]\n";

static const struct {
	const char *prefix;
	const char *suffix;
} cli_messages[] = {
	[CLI_LONG] = { "Unrecognised option ", "." },
	[CLI_SHORT] = { "Unrecognised short option ", "." },
	[CLI_VALUE] = { "Short option \"f\" in ", " requires a value." },
	[CLI_DELIMITER] = { "Option ",
	    " requires a value separated by \"=\"." },
	[CLI_EMPTY] = { "Option ", " requires a non-empty value." },
	[CLI_EXTRA] = { "Option ", " does not take a value." },
};

static int stderr_failed;
static int stderr_error;

/* Return the fixed description of a native cause and its status. */
static const char *
cause(int error, int *status)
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
		{ EBUSY, 1, NULL, "EBUSY" },
		{ EFAULT, 1, NULL, "EFAULT" },
		{ EFBIG, 1, NULL, "EFBIG" },
		{ EINTR, 1, NULL, "EINTR" },
		{ EMFILE, 1, NULL, "EMFILE" },
		{ EMLINK, 1, NULL, "EMLINK" },
		{ ENFILE, 1, NULL, "ENFILE" },
		{ ENOTEMPTY, 1, NULL, "ENOTEMPTY" },
		{ ENXIO, 1, NULL, "ENXIO" },
		{ EXDEV, 1, NULL, "EXDEV" },
#ifdef EDQUOT
		{ EDQUOT, 1, NULL, "EDQUOT" },
#endif
#ifdef ELOOP
		{ ELOOP, 1, NULL, "ELOOP" },
#endif
#ifdef EOVERFLOW
		{ EOVERFLOW, 1, NULL, "EOVERFLOW" },
#endif
#ifdef ETXTBSY
		{ ETXTBSY, 1, NULL, "ETXTBSY" },
#endif
	};
	static char native[64];
	size_t i;

	for (i = 0; i < LEN(causes); i++) {
		if (causes[i].error != error)
			continue;
		*status = causes[i].status;
		if (causes[i].reason)
			return causes[i].reason;
		snprintf(native, sizeof(native), "Native error %s (errno %d)",
		    causes[i].name, error);
		return native;
	}
	*status = 1;
	snprintf(native, sizeof(native), "Native error (errno %d)", error);
	return native;
}

/* Diagnostics are written in pieces; the first failure is kept. */
static void
put(const char *s)
{
	if (!stderr_failed && fputs(s, stderr) == EOF) {
		stderr_failed = 1;
		stderr_error = errno;
	}
}

static void
put_field(const char *s, size_t len)
{
	if (!stderr_failed && put_quoted(s, len, stderr) == EOF) {
		stderr_failed = 1;
		stderr_error = errno;
	}
}

static int
end_line(void)
{
	put("\n");
	if (!stderr_failed && fflush(stderr) == EOF) {
		stderr_failed = 1;
		stderr_error = errno;
	}
	return stderr_failed ? -1 : 0;
}

/* An error keeps its own status even if it cannot be reported. */
static int
end_error(int status)
{
	end_line();
	return status;
}

static int
end_warning(void)
{
	int status = 0;

	if (end_line() == -1)
		cause(stderr_error, &status);
	return status;
}

static int
warn_skip(const struct entry *e, const char *reason)
{
	put("leadnum: WARN: Skipping ");
	put_field(e->arg, strlen(e->arg));
	put(": ");
	put(reason);
	put(".");
	return end_warning();
}

static int
error_cause(const char *prefix, const char *path, int error)
{
	const char *reason;
	int status;

	reason = cause(error, &status);
	put(prefix);
	put_field(path, strlen(path));
	put(": ");
	put(reason);
	put(".");
	return end_error(status);
}

static int
error_rename(const struct entry *e, const char *shown, const char *reason,
    int status)
{
	put("leadnum: ERROR: Cannot rename ");
	put_field(e->arg, strlen(e->arg));
	put(" to ");
	put_field(shown, strlen(shown));
	put(": ");
	put(reason);
	put(".");
	return end_error(status);
}

static int
error_memory(void)
{
	put("leadnum: ERROR: Memory allocation failed.");
	return end_error(12);
}

static int
output_error(const char *operation, int error)
{
	const char *reason;
	int status;

	reason = cause(error, &status);
	put("leadnum: ERROR: Cannot ");
	put(operation);
	put(" standard output: ");
	put(reason);
	put(".");
	return end_error(status);
}

static int
print_info(const char *text)
{
	if (fputs(text, stdout) == EOF)
		return output_error("write", errno);
	if (fflush(stdout) == EOF)
		return output_error("flush", errno);
	return 0;
}

static int
print_rename(const struct entry *e, const char *shown)
{
	if (fputs("renamed: ", stdout) == EOF ||
	    put_quoted(e->arg, strlen(e->arg), stdout) == EOF ||
	    fputs(" -> ", stdout) == EOF ||
	    put_quoted(shown, strlen(shown), stdout) == EOF ||
	    putc('\n', stdout) == EOF)
		return output_error("write", errno);
	if (fflush(stdout) == EOF)
		return output_error("flush", errno);
	return 0;
}

static void
set_error(struct options *o, int error, const char *argument)
{
	if (o->error)
		return;
	o->error = error;
	o->argument = argument;
}

static void
set_option(struct options *o, int c)
{
	if (c == 'h' || c == 'H')
		o->help = 1;
	else if (c == 'V')
		o->version = 1;
	else if (c == 'L')
		o->license = 1;
	else if (c == 'v')
		o->verbose = 1;
	else if (c == 'n')
		o->dry_run = 1;
	else if (c == 'f')
		o->files++;
}

static void
long_option(struct options *o, const char *arg)
{
	static const struct {
		const char *name;
		int option;
	} long_options[] = {
		{ "file", 'f' },
		{ "keep-going", 'k' },
		{ "dry-run", 'n' },
		{ "verbose", 'v' },
		{ "help", 'h' },
		{ "version", 'V' },
		{ "license", 'L' },
		{ "licence", 'L' },
	};
	const char *name = arg + 2;
	const char *value;
	size_t len, i;

	value = strchr(name, '=');
	len = value ? (size_t)(value - name) : strlen(name);
	for (i = 0; i < LEN(long_options); i++)
		if (strlen(long_options[i].name) == len &&
		    !strncmp(long_options[i].name, name, len))
			break;
	if (i == LEN(long_options))
		set_error(o, CLI_LONG, arg);
	else if (long_options[i].option == 'f' && !value)
		set_error(o, CLI_DELIMITER, arg);
	else if (long_options[i].option == 'f' && !value[1])
		set_error(o, CLI_EMPTY, arg);
	else if (long_options[i].option != 'f' && value)
		set_error(o, CLI_EXTRA, arg);
	else
		set_option(o, long_options[i].option);
}

/* Identify the first unrecognised character of a short-option cluster. */
static void
short_error(struct options *o, const char *arg)
{
	const char *p;
	unsigned long cp;
	size_t len;

	if (o->error)
		return;
	for (p = arg + 1; *p && strchr("hHknLvV", *p); p++)
		;
	if (!*p)
		return;
	if (!(len = utf8_decode(p, strlen(p), &cp)))
		len = 1;
	set_error(o, CLI_SHORT, arg);
	o->flag = p;
	o->flag_len = len;
}

static int
print_dry_run(const struct entry *e, const char *shown)
{
	if (fputs("rename: ", stdout) == EOF ||
	    put_quoted(e->arg, strlen(e->arg), stdout) == EOF ||
	    fputs(" -> ", stdout) == EOF ||
	    put_quoted(shown, strlen(shown), stdout) == EOF ||
	    putc('\n', stdout) == EOF)
		return output_error("write", errno);
	if (fflush(stdout) == EOF)
		return output_error("flush", errno);
	return 0;
}

/*
 * Scan the option prefix without permuting arguments and return the
 * index of the first positional argument.
 */
static int
parse(int argc, char *argv[], struct options *o)
{
	const char *arg;
	int c, i;

	memset(o, 0, sizeof(*o));
	o->help = argc == 1;
	opterr = 0;
	for (i = 1; i < argc; i = optind) {
		arg = argv[i];
		if (arg[0] != '-' || !arg[1])
			break;
		if (!strcmp(arg, "--"))
			return i + 1;
		if (arg[1] == '-') {
			long_option(o, arg);
			optind = i + 1;
			continue;
		}
		/* Scan only this cluster and a possible -f value, never
		 * letting getopt advance to or permute a positional token. */
		while (optind == i) {
			c = getopt(i + 1 + (i + 1 < argc), argv, ":f:hHkLnVv");
			if (c == -1)
				break;
			if (c == '?')
				short_error(o, arg);
			else if (c == ':')
				set_error(o, CLI_VALUE, arg);
			else
				set_option(o, c);
		}
	}
	return i;
}

static int
cli_error(const struct options *o)
{
	put("leadnum: ERROR: ");
	put(cli_messages[o->error].prefix);
	if (o->error == CLI_SHORT) {
		put_field(o->flag, o->flag_len);
		put(" in ");
	}
	put_field(o->argument, strlen(o->argument));
	put(cli_messages[o->error].suffix);
	return end_error(255);
}

static int
selection_error(const char *message)
{
	put("leadnum: ERROR: ");
	put(message);
	return end_error(22);
}

/* Resolve the directory part of e->arg and append its final component. */
static int
resolve(struct entry *e)
{
	const char *slash;
	const char *end;
	char *dir = NULL;
	char *real;
	size_t len;
	int error = 0;

	if (!(slash = strrchr(e->arg, '/'))) {
		/* An empty pathname has no directory to resolve. */
		e->base = e->arg;
		real = fs_resolve(*e->arg ? "." : "", &error);
	} else {
		e->base = slash + 1;
		for (end = slash; end > e->arg && end[-1] == '/'; end--)
			;
		if (end == e->arg) {
			real = fs_resolve("/", &error);
		} else {
			if (!(dir = malloc(end - e->arg + 1)))
				return error_memory();
			memcpy(dir, e->arg, end - e->arg);
			dir[end - e->arg] = '\0';
			real = fs_resolve(dir, &error);
			free(dir);
		}
	}
	if (!real) {
		if (error == ENOMEM)
			return error_memory();
		return error_cause(
		    "leadnum: ERROR: Cannot resolve parent directory of ",
		    e->arg, error);
	}
	len = strlen(real);
	e->base_offset = len && real[len - 1] == '/' ? len : len + 1;
	if (!(e->path = malloc(e->base_offset + strlen(e->base) + 1))) {
		free(real);
		return error_memory();
	}
	memcpy(e->path, real, len);
	e->path[e->base_offset - 1] = '/';
	strcpy(e->path + e->base_offset, e->base);
	free(real);
	return 0;
}

static int
compare(const void *a, const void *b)
{
	const struct entry *x = a;
	const struct entry *y = b;
	int r;

	if ((r = strcmp(x->path, y->path)))
		return r;
	return x->index < y->index ? -1 : x->index > y->index;
}

/* Check the destination immediately before renaming onto it. */
static int
rename_entry(const struct entry *e, const char *target, const char *shown)
{
	const char *reason;
	int type, hidden, error, status;

	error = fs_inspect(target, &type, &hidden);
	if (error && error != ENOENT) {
		put("leadnum: ERROR: Cannot inspect destination ");
		put_field(shown, strlen(shown));
		put(" for ");
		return error_cause("", e->arg, error);
	}
	if (!error && type == FS_REGULAR)
		return error_rename(e, shown,
		    "Destination already exists as a regular file", 17);
	if (!error && type != FS_SYMLINK)
		return error_rename(e, shown,
		    "Destination is neither a regular file nor a "
		    "symbolic link", 1);
	if ((error = fs_rename(e->path, target))) {
		reason = cause(error, &status);
		return error_rename(e, shown, reason, status);
	}
	return 0;
}

static int
process_entry(const struct entry *e, int verbose, int dry_run)
{
	char *name = NULL;
	char *target = NULL;
	char *shown = NULL;
	size_t dir_len, len;
	int type, hidden, error, status;

	if ((error = fs_inspect(e->path, &type, &hidden)))
		return error_cause("leadnum: ERROR: Cannot inspect source ",
		    e->arg, error);
	if (type == FS_DIRECTORY) {
		put("leadnum: ERROR: Cannot process ");
		put_field(e->arg, strlen(e->arg));
		put(": Is a directory.");
		return end_error(21);
	}
	if (type == FS_OTHER)
		return warn_skip(e, "Unsupported file type");
	if (hidden)
		return warn_skip(e, "Marked hidden by filesystem attributes");
	switch (canonical_name(e->base, &name)) {
	case -1:
		return error_memory();
	case 0:
		return warn_skip(e, "No matching leading number");
	}
	if (!strcmp(name, e->base)) {
		free(name);
		return warn_skip(e, "Already in canonical form");
	}
	dir_len = e->base - e->arg;
	len = strlen(name);
	if (!(target = malloc(e->base_offset + len + 1)) ||
	    !(shown = malloc(dir_len + len + 1))) {
		status = error_memory();
	} else {
		memcpy(target, e->path, e->base_offset);
		strcpy(target + e->base_offset, name);
		memcpy(shown, e->arg, dir_len);
		strcpy(shown + dir_len, name);
		if (dry_run)
			return print_dry_run(e, shown);
		status = rename_entry(e, target, shown);
		if (!status && verbose)
			status = print_rename(e, shown);
	}
	free(name);
	free(target);
	free(shown);
	return status;
}

static int
process(char *args[], size_t n, int verbose, int dry_run)
{
	struct entry *entries;
	size_t i, j;
	int status = 0;

	if (n > MAX_ENTRIES) {
		put("leadnum: ERROR: Entry list exceeds the limit of 1024 "
		    "entries.");
		return end_error(7);
	}
	if (!(entries = calloc(n, sizeof(*entries))))
		return error_memory();
	for (i = 0; i < n && !status; i++) {
		entries[i].arg = args[i];
		entries[i].index = i;
		if (!utf8_valid(args[i])) {
			put("leadnum: ERROR: Invalid UTF-8 in pathname ");
			put_field(args[i], strlen(args[i]));
			put(".");
			status = end_error(42);
		} else {
			status = resolve(&entries[i]);
		}
	}
	if (!status) {
		qsort(entries, n, sizeof(*entries), compare);
		for (i = j = 0; i < n; i++) {
			if (j && !strcmp(entries[j - 1].path, entries[i].path))
				free(entries[i].path);
			else
				entries[j++] = entries[i];
		}
		n = j;
		for (i = 0; i < n && !status; i++)
			status = process_entry(&entries[i], verbose, dry_run);
	}
	for (i = 0; i < n; i++)
		free(entries[i].path);
	free(entries);
	return status;
}

int
main(int argc, char *argv[])
{
	struct options o;
	int first, count;

#ifdef SIGPIPE
	signal(SIGPIPE, SIG_IGN);
#endif
	/* Buffer diagnostics so that each line is written as a whole. */
	setvbuf(stderr, NULL, _IOFBF, BUFSIZ);
	first = parse(argc, argv, &o);
	if (o.help)
		return print_info(help);
	if (o.version)
		return print_info("leadnum " LEADNUM_VERSION "\n");
	if (o.license)
		return print_info(license);
	if (o.error)
		return cli_error(&o);
	count = first < argc ? argc - first : 0;
	if (o.files > 1)
		return selection_error(
		    "Option \"-f\" or \"--file\" may be given only once.");
	if (o.files && count)
		return selection_error("Cannot combine positional filenames "
		    "with \"-f\" or \"--file\".");
	if (!o.files && !count)
		return selection_error(
		    "No filenames or filename list specified.");
	if (o.files)
		return 0;
	return process(argv + first, count, o.verbose, o.dry_run);
}
