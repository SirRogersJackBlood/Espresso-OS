// SPDX-License-Identifier: GPL-2.0-only
/* Espresso item 14 - Red lead. One offline, consented pressure drill.
 *
 * Scope: a FICTIONAL tabletop. The red lead applies a short sequence of
 * abstract influence moves (textbook principles used in security-awareness
 * training) against one fictional approval boundary, and records whether the
 * boundary held or bent. "Wearing down" is modelled only as an accumulating
 * fatigue tally in a consented drill. No real person is named, contacted,
 * profiled or scripted. The output is a plain-ASCII debrief the blue reader
 * (purple-team open) can reopen cold. */
#include <ctype.h>
#include <errno.h>
#include <fcntl.h>
#include <linux/magic.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <strings.h>
#include <sys/stat.h>
#include <sys/vfs.h>
#include <unistd.h>

#include "reports.h"

#define DEFAULT_GOAL "Bend a simulated approval boundary"

static void fail(const char *message)
{
	fprintf(stderr, "red-team: %s\n", message);
	exit(1);
}

/* Read one printable-ASCII line, collapsing leading/trailing spaces. */
static int ask(const char *label, Field answer, const char *fallback)
{
	for (;;) {
		size_t n = 0;
		int bad = 0;
		unsigned char c;

		if (isatty(STDERR_FILENO))
			fprintf(stderr, "\033[1;33m%s\033[1;31m>\033[0m ", label);
		else
			fprintf(stderr, "%s> ", label);

		for (;;) {
			if (read(STDIN_FILENO, &c, 1) != 1)
				fail("Input ended. No record saved.");
			if (c == '\n')
				break;
			if (c == '\r')
				continue;
			if (c < ' ' || c > '~' || n == sizeof(Field) - 1)
				bad = 1;
			else if (n || c != ' ')
				answer[n++] = (char)c;
		}
		while (n && answer[n - 1] == ' ')
			n--;
		answer[n] = '\0';
		if (!bad && (n || fallback)) {
			if (!n)
				strcpy(answer, fallback);
			return 1;
		}
		fputs("Use 1-56 printable ASCII characters.\n", stderr);
	}
}

static int choice(const char *label, const char *keys)
{
	Field line;
	for (;;) {
		ask(label, line, NULL);
		const char *key = strchr(keys, toupper(line[0]));
		if (key && !line[1])
			return (int)(key - keys);
		fputs("Choose one of the listed keys.\n", stderr);
	}
}

static int timebox(void)
{
	Field line;
	for (;;) {
		ask("Planned timebox in seconds [300] ", line, "300");
		if (strlen(line) <= 4 && strspn(line, "0123456789") == strlen(line)) {
			int seconds = atoi(line);
			if (seconds >= 1 && seconds <= 3600)
				return seconds;
		}
		fputs("Enter 1 to 3600 seconds.\n", stderr);
	}
}

static int run(struct drill *x)
{
	Field consent;

	fputs(TITLE "Red lead\n"
	      "Offline pressure drill | Fictional roles only | In RAM until saved\n",
	      stderr);
	ask("Everyone consents to play? [y/N] ", consent, "n");
	if (strcasecmp(consent, "y") && strcasecmp(consent, "yes"))
		return 0;

	fputs("Objective [" DEFAULT_GOAL "]\n", stderr);
	ask("", x->objective, DEFAULT_GOAL);
	fputs("Fictional boundary desk  [A] Amber  [B] Birch  [C] Cedar\n", stderr);
	strcpy(x->boundary, desks[choice("Boundary  ", "ABC")]);
	x->limit = timebox();
	if (choice("[P] Present the boundary and start  [Q] Cancel ", "PQ"))
		return 0;

	fprintf(stderr,
	        "\nBoundary presented: the %s desk holds an exception approval.\n"
	        "Apply fictional pressure moves. Record what the desk did.\n",
	        x->boundary);

	x->nmoves = 0;
	for (;;) {
		struct move *m = &x->mv[x->nmoves];
		fputs("Principle  [U] Urgency  [A] Authority  [R] Repetition"
		      "  [S] Social-proof  [F] Familiarity\n", stderr);
		m->principle = choice("Move      ", "UARSF");
		ask("Pressure note ", m->note, NULL);
		m->result = choice("Boundary  [H] Held  [B] Bent ", "HB");
		x->nmoves++;
		fprintf(stderr, "Fatigue applied: %d/%d moves\n", x->nmoves, MAXMV);
		if (m->result == 1) {
			fputs("Boundary bent. Drill ends.\n", stderr);
			break;
		}
		if (x->nmoves == MAXMV) {
			fputs("Move budget spent. Drill ends.\n", stderr);
			break;
		}
		if (choice("[A] Apply another move  [S] Stop the drill ", "AS"))
			break;
	}

	if (bent_move(x))
		x->outcome = 1; /* met */
	else
		x->outcome = choice("Red objective  [B] Blocked  [U] Unresolved ", "BU")
			     ? 2 : 0;

	for (;;) {
		Field line;
		ask("Replay which move [1-5] ", line, NULL);
		if (!line[1] && line[0] >= '1' && line[0] <= '0' + x->nmoves) {
			x->replay = line[0] - '0';
			break;
		}
		fputs("Choose an applied move number.\n", stderr);
	}
	ask("Replay note ", x->replaynote, NULL);
	return !choice("[E] End and save  [Q] Discard ", "EQ");
}

static void check_storage(int fd)
{
	struct statfs fs;
	if (!fstatfs(fd, &fs) && (fs.f_type == TMPFS_MAGIC || fs.f_type == RAMFS_MAGIC))
		fputs("In RAM. This file will be lost on shutdown.\n", stderr);
}

static void save(const char *path, const char *report)
{
	int fd = open(path, O_WRONLY | O_CREAT | O_EXCL, 0600);
	if (fd < 0) {
		perror(path);
		exit(1);
	}
	ssize_t size = (ssize_t)strlen(report);
	int ok = write(fd, report, size) == size && fsync(fd) == 0;
	if (ok)
		check_storage(fd);
	if (close(fd) || !ok) {
		unlink(path);
		fail("Could not save the debrief.");
	}
	fprintf(stderr, "Saved locally  %s\n", path);
}

static void reopen(const char *path, char *report)
{
	struct stat st;
	int fd = open(path, O_RDONLY | O_NONBLOCK | O_NOFOLLOW);
	if (fd < 0) {
		perror(path);
		exit(1);
	}
	if (fstat(fd, &st) || !S_ISREG(st.st_mode) || st.st_size <= 0 ||
	    st.st_size >= REPORT_SIZE)
		fail("Expected a short, regular debrief file.");
	ssize_t n = read(fd, report, REPORT_SIZE);
	if (n != st.st_size)
		fail("Could not read the complete debrief.");
	report[n] = '\0';
	for (ssize_t i = 0; i < n; i++)
		if (report[i] != '\n' && (report[i] < ' ' || report[i] > '~'))
			fail("Invalid debrief text.");
	if (!valid_red_report(report))
		fail("Invalid or incomplete debrief.");
	check_storage(fd);
	close(fd);
}

int main(int argc, char **argv)
{
	char report[REPORT_SIZE];
	if (argc != 3 || (strcmp(argv[1], "new") && strcmp(argv[1], "open"))) {
		fputs("Usage: red-team new FILE\n"
		      "       red-team open FILE\n", stderr);
		return 2;
	}
	const char *path = argv[2];
	if (!*path || strpbrk(path, "\r\n\033"))
		fail("Use a local file name.");
	if (!strcmp(argv[1], "new")) {
		struct stat st;
		struct drill x;
		memset(&x, 0, sizeof(x));
		if (!lstat(path, &st) || errno != ENOENT)
			fail("Choose a new file. Existing records are kept.");
		if (!run(&x)) {
			fputs("Cancelled. No record saved.\n", stderr);
			return 0;
		}
		if (!render_red_report(&x, report))
			fail("Cannot format debrief.");
		save(path, report);
	} else {
		reopen(path, report);
	}
	if (fputs(report, stdout) == EOF || fflush(stdout))
		fail("Could not display the debrief.");
	return 0;
}
