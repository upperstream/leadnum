/* See LICENSE.txt for licensing terms. */

#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#include "match.h"
#include "text.h"

#define LEN(a) (sizeof(a) / sizeof((a)[0]))

enum { NONE, ASCII, FULLWIDTH };

static const struct {
	unsigned long first;
	unsigned long last;
	int value;
	int stop;
} single_forms[] = {
	{ 0x2460, 0x2473, 1, 0 },	/* circled 1-20 */
	{ 0x24EA, 0x24EA, 0, 0 },	/* circled 0 */
	{ 0x3251, 0x325F, 21, 0 },	/* circled 21-35 */
	{ 0x32B1, 0x32BF, 36, 0 },	/* circled 36-50 */
	{ 0x2474, 0x2487, 1, 0 },	/* parenthesised 1-20 */
	{ 0x2488, 0x249B, 1, 1 },	/* number full stop 1-20 */
	{ 0x24F5, 0x24FE, 1, 0 },	/* double circled 1-10 */
	{ 0x24FF, 0x24FF, 0, 0 },	/* negative circled 0 */
	{ 0x2776, 0x277F, 1, 0 },	/* dingbat negative circled 1-10 */
	{ 0x2780, 0x2789, 1, 0 },	/* dingbat circled sans-serif 1-10 */
	{ 0x278A, 0x2793, 1, 0 },	/* dingbat negative sans-serif 1-10 */
	{ 0x24EB, 0x24F4, 11, 0 },	/* negative circled 11-20 */
};

static const unsigned long wrappers[][2] = {
	{ 0x0028, 0x0029 },
	{ 0xFF08, 0xFF09 },
	{ 0x005B, 0x005D },
	{ 0xFF3B, 0xFF3D },
	{ 0x3010, 0x3011 },
	{ 0x3014, 0x3015 },
};

static const unsigned long punctuation[] = {
	0x002E, 0xFF0E, 0x3002, 0x3001, 0x30FB, 0x002D, 0xFF0D,
	0x2014, 0x2013, 0x005F, 0x003A, 0xFF1A,
};

/* Decode the code point at *p; 0 at the end of the name. */
static unsigned long
peek(const char *p, size_t *n)
{
	unsigned long cp;

	if (!*p) {
		*n = 0;
		return 0;
	}
	if (!(*n = utf8_decode(p, strlen(p), &cp))) {
		*n = 1;
		return 0xFFFFFFFF;
	}
	return cp;
}

static int
script(unsigned long cp)
{
	if (cp >= '0' && cp <= '9')
		return ASCII;
	if (cp >= 0xFF10 && cp <= 0xFF19)
		return FULLWIDTH;
	return NONE;
}

static int
is_space(unsigned long cp)
{
	return cp == 0x20 || cp == 0xA0 || cp == 0x3000;
}

static int
is_punctuation(unsigned long cp)
{
	size_t i;

	for (i = 0; i < LEN(punctuation); i++)
		if (cp == punctuation[i])
			return 1;
	return 0;
}

static int
is_ordinal(const char *p)
{
	static const char *const postfixes[] = { "st", "nd", "rd", "th" };
	char a, b;
	size_t i;

	a = p[0] | 0x20;
	b = p[0] ? p[1] | 0x20 : 0;
	for (i = 0; i < LEN(postfixes); i++)
		if (a == postfixes[i][0] && b == postfixes[i][1])
			return 1;
	return 0;
}

/*
 * Copy one digit run at *p without leading zeroes to *q.  Return 0 if
 * there is no run, -1 if an illegal continuation follows it.
 */
static int
digit_run(const char **p, char **q)
{
	const char *s = *p;
	char *start = *q;
	unsigned long cp;
	size_t n;
	int kind, k, d;

	if ((kind = script(cp = peek(s, &n))) == NONE)
		return 0;
	while (script(cp) == kind) {
		d = kind == ASCII ? cp - '0' : cp - 0xFF10;
		if (*q != start || d)
			*(*q)++ = '0' + d;
		s += n;
		cp = peek(s, &n);
	}
	if (*q == start)
		*(*q)++ = '0';
	*p = s;
	k = script(cp);
	if ((k != NONE && k != kind) || cp == 0x301C || cp == 0xFF5E)
		return -1;
	if (kind == ASCII && is_ordinal(s))
		return -1;
	return 1;
}

/* A digit run, decimal number, or range number. */
static int
numeric_form(const char **p, char **q)
{
	const char *s;
	size_t n;
	int r;

	if ((r = digit_run(p, q)) <= 0)
		return r;
	s = *p;
	if ((*s == '.' || *s == '-') && script(peek(s + 1, &n)) != NONE) {
		*(*q)++ = *s;
		*p = s + 1;
		return digit_run(p, q);
	}
	return 1;
}

/* Match the number token at *p, writing its canonical form to *q. */
static int
number_token(const char **p, char **q)
{
	unsigned long cp, next;
	size_t n, m, i;
	int r;

	cp = peek(*p, &n);
	for (i = 0; i < LEN(wrappers); i++) {
		if (cp != wrappers[i][0])
			continue;
		*p += n;
		if ((r = numeric_form(p, q)) <= 0)
			return r;
		if (peek(*p, &n) != wrappers[i][1])
			return 0;
		*p += n;
		return 1;
	}
	if (script(cp) != NONE) {
		if ((r = numeric_form(p, q)) <= 0)
			return r;
		cp = peek(*p, &n);
		if (cp == ')' || cp == 0xFF09)
			*p += n;
		return 1;
	}
	for (i = 0; i < LEN(single_forms); i++) {
		if (cp < single_forms[i].first || cp > single_forms[i].last)
			continue;
		next = peek(*p + n, &m);
		if (script(next) != NONE)
			return -1;
		if (single_forms[i].stop && (next == '.' || next == 0xFF0E))
			return -1;
		*q += sprintf(*q, "%lu",
		    cp - single_forms[i].first + single_forms[i].value);
		*p += n;
		return 1;
	}
	return 0;
}

/*
 * Rewrite a leading number in name.  Return 1 with a newly allocated
 * *out, 0 if the name does not match, or -1 if allocation fails.
 */
int
canonical_name(const char *name, char **out)
{
	const char *p = name;
	char *buf, *q;
	unsigned long cp;
	size_t n;

	/* The canonical form never exceeds the source, plus one space. */
	if (!(buf = malloc(strlen(name) + 4)))
		return -1;
	q = buf;
	if (number_token(&p, &q) <= 0)
		goto none;
	cp = peek(p, &n);
	if (is_punctuation(cp)) {
		p += n;
		cp = peek(p, &n);
		if (is_punctuation(cp))
			goto none;
		if (is_space(cp)) {
			p += n;
			if (is_space(peek(p, &n)))
				goto none;
		}
	} else if (is_space(cp)) {
		p += n;
		if (is_space(peek(p, &n)))
			goto none;
	}
	if (!*p)
		goto none;
	*q++ = ' ';
	strcpy(q, p);
	*out = buf;
	return 1;
none:
	free(buf);
	return 0;
}
