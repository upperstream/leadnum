/* See LICENSE.txt for licensing terms. */

/* Expose realpath(3), lstat(2), and BSD st_flags where available. */
#define _DEFAULT_SOURCE

#include <sys/stat.h>

#include <errno.h>
#include <stdio.h>
#include <stdlib.h>

#include "fs.h"

/* Resolve a directory to a newly allocated absolute pathname. */
char *
fs_resolve(const char *dir, int *error)
{
	char *path;

	if (!(path = realpath(dir, NULL)))
		*error = errno;
	return path;
}

/* Inspect an entry without following a final symbolic link. */
int
fs_inspect(const char *path, int *type, int *hidden)
{
	struct stat st;

	if (lstat(path, &st) == -1)
		return errno;
	if (S_ISREG(st.st_mode))
		*type = FS_REGULAR;
	else if (S_ISDIR(st.st_mode))
		*type = FS_DIRECTORY;
	else if (S_ISLNK(st.st_mode))
		*type = FS_SYMLINK;
	else
		*type = FS_OTHER;
#ifdef UF_HIDDEN
	*hidden = (st.st_flags & UF_HIDDEN) != 0;
#else
	*hidden = 0;
#endif
	return 0;
}

int
fs_rename(const char *from, const char *to)
{
	return rename(from, to) == -1 ? errno : 0;
}
