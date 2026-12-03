/* See LICENSE.txt for licensing terms. */

#include <stdio.h>
#include <string.h>

#include "text.h"

/* General Category Cf, generated with Perl from Unicode 15.0.0. */
static const struct {
	unsigned long first;
	unsigned long last;
} format_chars[] = {
	{ 0xAD, 0xAD },
	{ 0x600, 0x605 },
	{ 0x61C, 0x61C },
	{ 0x6DD, 0x6DD },
	{ 0x70F, 0x70F },
	{ 0x890, 0x891 },
	{ 0x8E2, 0x8E2 },
	{ 0x180E, 0x180E },
	{ 0x200B, 0x200F },
	{ 0x202A, 0x202E },
	{ 0x2060, 0x2064 },
	{ 0x2066, 0x206F },
	{ 0xFEFF, 0xFEFF },
	{ 0xFFF9, 0xFFFB },
	{ 0x110BD, 0x110BD },
	{ 0x110CD, 0x110CD },
	{ 0x13430, 0x1343F },
	{ 0x1BCA0, 0x1BCA3 },
	{ 0x1D173, 0x1D17A },
	{ 0xE0001, 0xE0001 },
	{ 0xE0020, 0xE007F },
};

/* Decode one well-formed UTF-8 sequence; return its length or 0. */
size_t
utf8_decode(const char *s, size_t len, unsigned long *cp)
{
	const unsigned char *p = (const unsigned char *)s;
	unsigned long c;
	unsigned long min;
	size_t n, i;

	if (!len)
		return 0;
	if (p[0] < 0x80) {
		*cp = p[0];
		return 1;
	} else if (p[0] >= 0xC2 && p[0] <= 0xDF) {
		n = 2;
		c = p[0] & 0x1F;
		min = 0x80;
	} else if (p[0] >= 0xE0 && p[0] <= 0xEF) {
		n = 3;
		c = p[0] & 0x0F;
		min = 0x800;
	} else if (p[0] >= 0xF0 && p[0] <= 0xF4) {
		n = 4;
		c = p[0] & 0x07;
		min = 0x10000;
	} else {
		return 0;
	}
	if (len < n)
		return 0;
	for (i = 1; i < n; i++) {
		if ((p[i] & 0xC0) != 0x80)
			return 0;
		c = c << 6 | (p[i] & 0x3F);
	}
	if (c < min || c > 0x10FFFF || (c >= 0xD800 && c <= 0xDFFF))
		return 0;
	*cp = c;
	return n;
}

int
utf8_valid(const char *s)
{
	size_t len = strlen(s);
	size_t n;
	unsigned long cp;

	for (; len; s += n, len -= n)
		if (!(n = utf8_decode(s, len, &cp)))
			return 0;
	return 1;
}

static int
is_escaped(unsigned long cp)
{
	size_t i;

	if (cp <= 0x9F || cp == 0x2028 || cp == 0x2029)
		return 1;
	for (i = 0; i < sizeof(format_chars) / sizeof(format_chars[0]); i++)
		if (cp >= format_chars[i].first && cp <= format_chars[i].last)
			return 1;
	return 0;
}

/* Write s as a quoted field with the approved escapes. */
int
put_quoted(const char *s, size_t len, FILE *fp)
{
	unsigned long cp;
	size_t n;
	int r;

	if (putc('"', fp) == EOF)
		return EOF;
	for (; len; s += n, len -= n) {
		if (!(n = utf8_decode(s, len, &cp))) {
			n = 1;
			r = fprintf(fp, "\\x%02X", (unsigned char)*s);
		} else if (cp == '"' || cp == '\\') {
			r = fprintf(fp, "\\%c", (int)cp);
		} else if (cp == '\t') {
			r = fputs("\\t", fp);
		} else if (cp == '\r') {
			r = fputs("\\r", fp);
		} else if (cp == '\n') {
			r = fputs("\\n", fp);
		} else if (cp >= 0x20 && cp < 0x7F) {
			r = putc((int)cp, fp);
		} else if (cp < 0x80) {
			r = fprintf(fp, "\\x%02lX", cp);
		} else if (is_escaped(cp)) {
			r = fprintf(fp, "\\u{%lX}", cp);
		} else {
			r = fwrite(s, 1, n, fp) == n ? 0 : EOF;
		}
		if (r < 0)
			return EOF;
	}
	return putc('"', fp) == EOF ? EOF : 0;
}
