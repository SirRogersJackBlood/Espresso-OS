// SPDX-License-Identifier: GPL-2.0-only
/*
 * brew — Café OS system fetch. The amber coffee cup beside system info.
 * Static, dependency-free. Reads /proc + uname(). Shipped on Core.
 *
 *   brew           full fetch
 *   brew -n        no color
 */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/utsname.h>
#include <unistd.h>

#define AMBER  "\033[0;33m"
#define BRIGHT "\033[1;33m"
#define CREAM  "\033[0;37m"
#define OFF    "\033[0m"

static int color = 1;
static const char *C(const char *s) { return color ? s : ""; }

/* The cup, line by line (amber). 9 rows to pair with the info column. */
static const char *CUP[] = {
	"       ( (",
	"        ) )",
	"     .________.",
	"     |        |]",
	"     |        |",
	"     |        |",
	"     '________'",
	"    '~~~~~~~~~~'",
	"     c a f e  O S",
};
#define CUP_ROWS (int)(sizeof(CUP) / sizeof(CUP[0]))

/* First matching line's value after `key` in a /proc file, e.g. "MemTotal:". */
static int proc_field(const char *path, const char *key, char *out, size_t cap)
{
	FILE *f = fopen(path, "r");
	char line[512];
	size_t kl = strlen(key);

	out[0] = 0;
	if (!f)
		return -1;
	while (fgets(line, sizeof(line), f)) {
		if (!strncmp(line, key, kl)) {
			const char *p = line + kl;

			while (*p == ' ' || *p == '\t' || *p == ':')
				p++;
			line[strcspn(line, "\n")] = 0;
			strncpy(out, p, cap - 1);
			out[cap - 1] = 0;
			fclose(f);
			return 0;
		}
	}
	fclose(f);
	return -1;
}

/* PRETTY_NAME from /etc/os-release (strips surrounding quotes). */
static void osname(char *out, size_t cap)
{
	FILE *f = fopen("/etc/os-release", "r");
	char line[256];

	strncpy(out, "Café OS (Core)", cap - 1);
	out[cap - 1] = 0;
	if (!f)
		return;
	while (fgets(line, sizeof(line), f)) {
		if (!strncmp(line, "PRETTY_NAME=", 12)) {
			char *p = line + 12, *q;

			line[strcspn(line, "\n")] = 0;
			if (*p == '"') p++;
			q = p + strlen(p);
			if (q > p && q[-1] == '"') q[-1] = 0;
			strncpy(out, p, cap - 1);
			out[cap - 1] = 0;
			break;
		}
	}
	fclose(f);
}

static void human(long kb, char *out, size_t cap)
{
	if (kb >= 1024 * 1024)
		snprintf(out, cap, "%.1f GiB", kb / 1024.0 / 1024.0);
	else
		snprintf(out, cap, "%ld MiB", kb / 1024);
}

int main(int argc, char **argv)
{
	struct utsname u;
	char host[128] = "cafe", mt[64] = "", ma[64] = "", cpu[128] = "", os[96];
	const char *cuplabel;
	char memline[96] = "?", uptime_s[48] = "?";
	const char *shell = getenv("SHELL");
	char *info[9];
	int i;
	double up = 0;
	FILE *f;

	for (i = 1; i < argc; i++)
		if (!strcmp(argv[i], "-n")) color = 0;
	if (!isatty(1)) color = 0;

	uname(&u);
	gethostname(host, sizeof(host));
	if (!shell) shell = "/bin/bash";

	if ((f = fopen("/proc/uptime", "r"))) {
		if (fscanf(f, "%lf", &up) == 1) {
			int h = (int)up / 3600, m = ((int)up % 3600) / 60;

			snprintf(uptime_s, sizeof(uptime_s), "%dh %dm", h, m);
		}
		fclose(f);
	}
	if (!proc_field("/proc/meminfo", "MemTotal:", mt, sizeof(mt))) {
		long total = 0, avail = 0;

		sscanf(mt, "%ld", &total);
		if (!proc_field("/proc/meminfo", "MemAvailable:", ma, sizeof(ma)))
			sscanf(ma, "%ld", &avail);
		char ut[32], at[32];

		human(total - avail, ut, sizeof(ut));
		human(total, at, sizeof(at));
		snprintf(memline, sizeof(memline), "%s / %s", ut, at);
	}
	proc_field("/proc/cpuinfo", "model name", cpu, sizeof(cpu));
	if (!cpu[0]) strcpy(cpu, "unknown");

	/* Build the info column (label: value). */
	static char b[9][192];
	snprintf(b[0], sizeof(b[0]), "%sroot%s@%s%s%s", C(BRIGHT), C(OFF), C(BRIGHT), host, C(OFF));
	snprintf(b[1], sizeof(b[1]), "%s-----------------%s", C(AMBER), C(OFF));
	osname(os, sizeof(os));
	snprintf(b[2], sizeof(b[2]), "%sOS%s      %s", C(AMBER), C(OFF), os);
	/* Edition label inside the cup (last CUP row). */
	cuplabel = strstr(os, "Espresso") ? "   e s p r e s s o" : "     c a f e  O S";
	snprintf(b[3], sizeof(b[3]), "%sKernel%s  %s", C(AMBER), C(OFF), u.release);
	snprintf(b[4], sizeof(b[4]), "%sArch%s    %s", C(AMBER), C(OFF), u.machine);
	snprintf(b[5], sizeof(b[5]), "%sUptime%s  %s", C(AMBER), C(OFF), uptime_s);
	snprintf(b[6], sizeof(b[6]), "%sShell%s   %s", C(AMBER), C(OFF), shell);
	snprintf(b[7], sizeof(b[7]), "%sMemory%s  %s", C(AMBER), C(OFF), memline);
	snprintf(b[8], sizeof(b[8]), "%sCPU%s     %s", C(AMBER), C(OFF), cpu);
	for (i = 0; i < 9; i++) info[i] = b[i];

	putchar('\n');
	for (i = 0; i < CUP_ROWS; i++)
		printf("  %s%-18s%s %s\n", C(AMBER),
		       i == CUP_ROWS - 1 ? cuplabel : CUP[i], C(OFF),
		       i < 9 ? info[i] : "");
	putchar('\n');
	return 0;
}
