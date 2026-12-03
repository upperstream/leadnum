/* See LICENSE.txt for licensing terms. */

enum { FS_REGULAR, FS_DIRECTORY, FS_SYMLINK, FS_OTHER };

char *fs_resolve(const char *dir, int *error);
int fs_inspect(const char *path, int *type, int *hidden);
int fs_rename(const char *from, const char *to);
