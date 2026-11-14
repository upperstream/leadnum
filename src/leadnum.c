/* See LICENSE.txt for licensing terms. */

#include <stdio.h>

extern const char *license;

int
main(void)
{
	fputs(license, stdout);
	return 0;
}
