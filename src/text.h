/* See LICENSE.txt for licensing terms. */

size_t utf8_decode(const char *s, size_t len, unsigned long *cp);
int utf8_valid(const char *s);
int put_quoted(const char *s, size_t len, FILE *fp);
