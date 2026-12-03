// SPDX-License-Identifier: GPL-2.0-only
/*
 * netmap — Espresso OS network map. Renders an nmap XML scan as a themed
 * host/port tree. A "mod" over nmap: it parses `nmap -oX` output.
 * Static, dependency-free.
 *
 *   nmap -oX - 10.0.2.0/24 | netmap
 *   netmap scan.xml
 *
 * Espresso roast palette: red frame (hot/pentest), amber hosts, dim ports.
 */
#include <ctype.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>

#define RED    "\033[1;31m"
#define AMBER  "\033[0;33m"
#define BRIGHT "\033[1;33m"
#define DIM    "\033[2;37m"
#define GREEN  "\033[0;32m"
#define OFF    "\033[0m"

static int color = 1;
static const char *C(const char *s) { return color ? s : ""; }

/* Return pointer just past `needle` within [p,end), or NULL. */
static const char *find(const char *p, const char *end, const char *needle)
{
	size_t n = strlen(needle);

	for (; p + n <= end; p++)
		if (!memcmp(p, needle, n))
			return p + n;
	return NULL;
}

/* Nmap also emits <hosthint> records and a <hosts> count in <runstats>. */
static const char *next_host(const char *p, const char *end)
{
	while ((p = find(p, end, "<host")) != NULL) {
		if (p < end && (*p == '>' || isspace((unsigned char)*p)))
			return p;
	}
	return NULL;
}

/* Copy the attribute value starting at `p` (expects: ...="value"...). */
static int attr(const char *p, const char *end, char *out, size_t cap)
{
	const char *q;
	size_t n;

	if (!p || p >= end || *p != '"')
		return -1;
	p++;
	for (q = p; q < end && *q != '"'; q++)
		;
	n = (size_t)(q - p);
	if (n >= cap)
		n = cap - 1;
	memcpy(out, p, n);
	out[n] = 0;
	return 0;
}

int main(int argc, char **argv)
{
	char *buf;
	size_t cap = 1 << 16, len = 0;
	const char *p, *end, *host, *hend;
	FILE *f = stdin;
	int i, nhosts = 0, nports_total = 0;

	for (i = 1; i < argc; i++) {
		if (!strcmp(argv[i], "-n")) color = 0;
		else if (argv[i][0] != '-') f = fopen(argv[i], "rb");
	}
	if (!f) { fprintf(stderr, "netmap: cannot open input\n"); return 1; }
	if (!isatty(1)) color = 0;

	buf = malloc(cap);
	if (!buf) return 1;
	for (;;) {
		size_t got;

		if (len + 4096 > cap) { cap *= 2; buf = realloc(buf, cap); if (!buf) return 1; }
		got = fread(buf + len, 1, 4096, f);
		len += got;
		if (got < 4096) break;
	}
	end = buf + len;

	/* First pass: count hosts/ports for the header. */
	for (p = buf; (p = next_host(p, end)); nhosts++) {
		const char *he = find(p, end, "</host>");
		const char *pp = p;

		if (!he) break;
		while ((pp = find(pp, he, "<port ")) && pp < he) {
			const char *pe = find(pp, he, "</port>");

			if (!pe) pe = he;
			if (find(pp, pe, "<state state=\"open\""))
				nports_total++;
			pp = pe;
		}
		p = he;
	}

	printf("%s┌─ %s☕ ESPRESSO %s· network map%s\n",
	       C(RED), C(BRIGHT), C(RED), C(OFF));
	printf("%s topology %s·%s %d host%s %s·%s %d open port%s%s\n",
	       C(AMBER), C(RED), C(AMBER), nhosts, nhosts == 1 ? "" : "s",
	       C(RED), C(AMBER), nports_total, nports_total == 1 ? "" : "s", C(OFF));
	printf("%s   ┌─────────┐%s\n", C(RED), C(OFF));
	printf("%s   │ scanner │%s\n", C(RED), C(OFF));
	printf("%s   └───┬─────┘%s\n", C(RED), C(OFF));

	/* Second pass: render each host. */
	host = buf;
	i = 0;
	while ((host = next_host(host, end))) {
		char addr[64] = "?", name[128] = "", state[16] = "";
		const char *a, *s, *pr;

		hend = find(host, end, "</host>");
		if (!hend) break;
		a = find(host, hend, "<address addr=");
		if (a) attr(a, hend, addr, sizeof(addr));
		s = find(host, hend, "<status state=");
		if (s) attr(s, hend, state, sizeof(state));
		a = find(host, hend, "<hostname name=");
		if (a) attr(a, hend, name, sizeof(name));

		int last = (next_host(hend, end) == NULL);
		const char *cont = last ? "      " : "│     ";

		printf("%s       %s%s● %s%s%s", C(RED),
		       last ? "└──" : "├──", C(OFF),
		       C(BRIGHT), addr, C(OFF));
		if (name[0]) printf("  %s%s%s", C(AMBER), name, C(OFF));
		if (state[0] && strcmp(state, "up")) printf("  %s(%s)%s", C(DIM), state, C(OFF));
		putchar('\n');

		/* Ports */
		pr = host;
		while ((pr = find(pr, hend, "<port ")) && pr < hend) {
			char proto[8] = "", portid[8] = "", pstate[16] = "", svc[32] = "";
			const char *pe = find(pr, hend, "</port>");
			const char *x;

			if (!pe) pe = hend;
			x = find(pr, pe, "protocol="); if (x) attr(x, pe, proto, sizeof(proto));
			x = find(pr, pe, "portid=");   if (x) attr(x, pe, portid, sizeof(portid));
			x = find(pr, pe, "<state state="); if (x) attr(x, pe, pstate, sizeof(pstate));
			x = find(pr, pe, "<service name="); if (x) attr(x, pe, svc, sizeof(svc));
			if (!strcmp(pstate, "open"))
				printf("%s       %s%s%s/%s  %s%s%s\n", C(RED), cont, C(OFF),
				       portid, proto, C(GREEN), svc[0] ? svc : "?", C(OFF));
			pr = pe;
		}
		host = hend;
		i++;
	}
	printf("%s   └─ end of map%s\n", C(RED), C(OFF));
	free(buf);
	return 0;
}
