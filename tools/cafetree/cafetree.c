// SPDX-License-Identifier: GPL-2.0-only
/*
 * cafetree — a coffee-themed directory tree for Café OS.
 * Static, dependency-free. Shipped as `tree` on Core.
 *
 *   tree [options] [path]
 *     -L N     descend at most N levels
 *     -a       include dotfiles
 *     -d       directories only
 *     --ascii  ASCII branches/markers (for dumb terminals)
 *     -n       no color
 */
#include <dirent.h>
#include <errno.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/stat.h>
#include <unistd.h>

/* Café OS amber = VGA color 3 (brown) on the console; bright for emphasis. */
#define AMBER  "\033[0;33m"
#define BRIGHT "\033[1;33m"
#define DIM    "\033[2;33m"
#define OFF    "\033[0m"

static int opt_all, opt_dirs, opt_ascii, opt_color = 1, max_depth = 32;
static long n_dirs, n_files;

static const char *C(const char *code) { return opt_color ? code : ""; }

/* Glyphs: Unicode by default (console font has them), ASCII with --ascii. */
static const char *g_branch(void)  { return opt_ascii ? "|-- " : "├─ "; }
static const char *g_last(void)    { return opt_ascii ? "`-- " : "└─ "; }
static const char *g_vert(void)    { return opt_ascii ? "|   " : "│  "; }
static const char *g_space(void)   { return "   "; }
static const char *g_dir(void)     { return opt_ascii ? "[+] " : "▸ "; }   /* ▸ */
static const char *g_file(void)    { return opt_ascii ? "- "   : "• "; }   /* • */

static int cmp(const void *a, const void *b)
{
	return strcmp(*(const char *const *)a, *(const char *const *)b);
}

/* Read dir entries (dirs first, then files; each group sorted). */
static int list_dir(const char *path, char ***dirs, int *nd, char ***files, int *nf)
{
	DIR *d = opendir(path);
	struct dirent *e;
	int cd = 0, cf = 0;

	if (!d)
		return -1;
	*dirs = NULL; *files = NULL; *nd = 0; *nf = 0;
	while ((e = readdir(d))) {
		char full[4096];
		struct stat st;
		int isdir;

		if (!strcmp(e->d_name, ".") || !strcmp(e->d_name, ".."))
			continue;
		if (!opt_all && e->d_name[0] == '.')
			continue;
		snprintf(full, sizeof(full), "%s/%s", path, e->d_name);
		if (lstat(full, &st))
			continue;
		isdir = S_ISDIR(st.st_mode);
		if (!isdir && opt_dirs)
			continue;
		if (isdir) {
			*dirs = realloc(*dirs, (cd + 1) * sizeof(char *));
			(*dirs)[cd++] = strdup(e->d_name);
		} else {
			*files = realloc(*files, (cf + 1) * sizeof(char *));
			(*files)[cf++] = strdup(e->d_name);
		}
	}
	closedir(d);
	qsort(*dirs, cd, sizeof(char *), cmp);
	qsort(*files, cf, sizeof(char *), cmp);
	*nd = cd; *nf = cf;
	return 0;
}

static void walk(const char *path, const char *prefix, int depth)
{
	char **dirs, **files;
	int nd, nf, i, total;

	if (depth > max_depth)
		return;
	if (list_dir(path, &dirs, &nd, &files, &nf))
		return;
	total = nd + nf;
	for (i = 0; i < total; i++) {
		int is_dir = i < nd;
		int last = (i == total - 1);
		const char *name = is_dir ? dirs[i] : files[i - nd];

		printf("%s%s%s%s", C(DIM), prefix, last ? g_last() : g_branch(), C(OFF));
		if (is_dir) {
			printf("%s%s%s%s\n", C(AMBER), g_dir(), name, C(OFF));
			n_dirs++;
			if (depth < max_depth) {
				char sub[4096], pfx[2048];

				snprintf(sub, sizeof(sub), "%s/%s", path, name);
				snprintf(pfx, sizeof(pfx), "%s%s", prefix,
					 last ? g_space() : g_vert());
				walk(sub, pfx, depth + 1);
			}
		} else {
			printf("%s%s%s%s\n", C(OFF), g_file(), name, C(OFF));
			n_files++;
		}
	}
	for (i = 0; i < nd; i++) free(dirs[i]);
	for (i = 0; i < nf; i++) free(files[i]);
	free(dirs); free(files);
}

int main(int argc, char **argv)
{
	const char *root = ".";
	int i;

	if (!isatty(1))
		opt_color = 0;
	for (i = 1; i < argc; i++) {
		if (!strcmp(argv[i], "-a")) opt_all = 1;
		else if (!strcmp(argv[i], "-d")) opt_dirs = 1;
		else if (!strcmp(argv[i], "-n")) opt_color = 0;
		else if (!strcmp(argv[i], "--ascii")) opt_ascii = 1;
		else if (!strcmp(argv[i], "-L") && i + 1 < argc) max_depth = atoi(argv[++i]);
		else if (argv[i][0] != '-') root = argv[i];
		else { fprintf(stderr, "usage: tree [-a] [-d] [-n] [--ascii] [-L N] [path]\n"); return 2; }
	}

	/* Header */
	printf("%s┌─ %s☕ %s%s · %s%s\n", C(AMBER), C(BRIGHT),
	       C(AMBER), "café OS", root, C(OFF));
	printf("%s%s%s%s\n", C(BRIGHT), g_dir(), root, C(OFF));
	walk(root, "", 1);
	printf("%s└─ %ld director%s · %ld file%s%s\n", C(AMBER),
	       n_dirs, n_dirs == 1 ? "y" : "ies", n_files, n_files == 1 ? "" : "s", C(OFF));
	return 0;
}
