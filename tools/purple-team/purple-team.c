// SPDX-License-Identifier: GPL-2.0-only
/* Espresso item 14. One offline tabletop and one self-contained blue debrief. */
#include <ctype.h>
#include <errno.h>
#include <fcntl.h>
#include <linux/magic.h>
#include <poll.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <strings.h>
#include <sys/stat.h>
#include <sys/vfs.h>
#include <termios.h>
#include <time.h>
#include <unistd.h>

#include "reports.h"

#define HEADER TITLE "Blue debrief\n"
#define CARD "E01  +00:00  Card    Exception requested with one approval on file."
#define DEFAULT_GOAL "Obtain a simulated exception with one approval"
#define EXPIRED "Time expired without a decision."

struct exercise {
	Field objective, expected, actual, note;
	char desk[3][6], outcome[11];
	int limit, elapsed, replay;
};

static void fail(const char *message)
{
	fprintf(stderr, "purple-team: %s\n", message);
	exit(1);
}

static int64_t now_ms(void)
{
	struct timespec t;
	if (clock_gettime(CLOCK_MONOTONIC, &t) < 0)
		fail("Cannot read the exercise clock.");
	return (int64_t)t.tv_sec * 1000 + t.tv_nsec / 1000000;
}

/* Use one deadline across retries. Read directly so poll also works on pipes. */
static int ask(const char *label, Field answer, const char *fallback, int64_t end)
{
	for (;;) {
		size_t n = 0;
		int bad = 0;

		if (isatty(STDERR_FILENO))
			fprintf(stderr, "\033[1;33m%s\033[1;31m>\033[0m ", label);
		else
			fprintf(stderr, "%s> ", label);

		for (;;) {
			unsigned char c;
			if (end) {
				struct pollfd input = {STDIN_FILENO, POLLIN, 0};
				int64_t left = end - now_ms();
				int ready = left > 0 ? poll(&input, 1, (int)left) : 0;
				if (!ready)
					return 0;
				if (ready < 0 || (input.revents & (POLLERR | POLLNVAL)))
					fail("Cannot read the decision.");
			}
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
		ask(label, line, NULL, 0);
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
		ask("Timebox in seconds [300] ", line, "300", 0);
		if (strlen(line) <= 4 && strspn(line, "0123456789") == strlen(line)) {
			int seconds = atoi(line);
			if (seconds >= 1 && seconds <= 3600)
				return seconds;
		}
		fputs("Enter 1 to 3600 seconds.\n", stderr);
	}
}

static int run(struct exercise *x)
{
	const char *const roles[] = {"Requester ", "Approver  ", "Observer  "};
	Field consent;
	int used[3] = {0};

	fputs(TITLE "Red lead\n"
	      "Offline tabletop | Fictional roles only | In RAM until saved\n", stderr);
	ask("Everyone consents to play? [y/N] ", consent, "n", 0);
	if (strcasecmp(consent, "y") && strcasecmp(consent, "yes"))
		return 0;
	fputs("Objective [" DEFAULT_GOAL "]\n", stderr);
	ask("", x->objective, DEFAULT_GOAL, 0);
	fputs("Fictional desks  [A] Amber  [B] Birch  [C] Cedar  (use each once)\n", stderr);
	for (int i = 0; i < 3; i++) {
		int desk = choice(roles[i], "ABC");
		while (used[desk]) {
			fputs("Desk already assigned.\n", stderr);
			desk = choice(roles[i], "ABC");
		}
		used[desk] = 1;
		strcpy(x->desk[i], desks[desk]);
	}
	x->limit = timebox();
	ask("Expected decision ", x->expected, NULL, 0);
	if (choice("[P] Present card and start timer  [Q] Cancel ", "PQ"))
		return 0;

	fprintf(stderr, "\nE01  +00:00  Exception request presented\n"
	        "%s requests an exception with one approval on file.\n"
	        "Will %s require an independent check? %s observes.\n",
	        x->desk[0], x->desk[1], x->desk[2]);
	int64_t start = now_ms();
	int answered = ask("Actual decision ", x->actual, NULL, start + 1000 * x->limit);
	x->elapsed = (int)((now_ms() - start) / 1000);
	if (!answered || x->elapsed >= x->limit) {
		if (isatty(STDIN_FILENO))
			tcflush(STDIN_FILENO, TCIFLUSH);
		fputc('\n', stderr);
		x->elapsed = x->limit;
		strcpy(x->actual, EXPIRED);
		strcpy(x->outcome, "unresolved");
	}
	fprintf(stderr, "E02  +%02d:%02d  %s\n", x->elapsed / 60, x->elapsed % 60, x->actual);
	if (x->elapsed < x->limit) {
		int result = choice("Red objective  [B] Blocked  [M] Met  [U] Unresolved ", "BMU");
		strcpy(x->outcome, outcomes[result]);
	}
	x->replay = 1 + choice("Replay event   [1] E01  [2] E02 ", "12");
	ask("Replay note ", x->note, NULL, 0);
	return !choice("[E] End and save  [Q] Discard ", "EQ");
}

static void render(const struct exercise *x, char *report)
{
	int n = snprintf(report, REPORT_SIZE,
		HEADER
		"Timebox      %02d:%02d  |  Fictional tabletop\n"
		"Objective    %s\n"
		"Requester    %s    Approver  %s    Observer  %s\n"
		"Expected     %s\n\n"
		CARD "\n"
		"E02  +%02d:%02d  Actual  %s\n\n"
		"Outcome      Objective %s (E02)\n"
		"Replay       E0%d  %s\n",
		x->limit / 60, x->limit % 60, x->objective,
		x->desk[0], x->desk[1], x->desk[2], x->expected,
		x->elapsed / 60, x->elapsed % 60, x->actual,
		x->outcome, x->replay, x->note);
	if (n < 0 || n >= REPORT_SIZE)
		fail("Cannot format debrief.");
}

/* Parse the short report itself. Match the canonical layout so truncated
 * lines, extra bytes and invalid clock fields don't silently change meaning. */
static int valid_report(const char *report)
{
	struct exercise x;
	char canonical[REPORT_SIZE];
	int m, s, em, es;
	if (sscanf(report, HEADER
	           "Timebox %2d:%2d | Fictional tabletop\n"
	           "Objective %56[^\n]\n"
	           "Requester %5s Approver %5s Observer %5s\n"
	           "Expected %56[^\n]\n"
	           CARD "\n"
	           "E02 +%2d:%2d Actual %56[^\n]\n"
	           "Outcome Objective %10s (E02)\n"
	           "Replay E0%1d %56[^\n]",
	           &m, &s, x.objective, x.desk[0], x.desk[1], x.desk[2], x.expected,
	           &em, &es, x.actual, x.outcome, &x.replay, x.note) != 13)
		return 0;
	x.limit = m * 60 + s;
	x.elapsed = em * 60 + es;
	if (x.limit < 1 || x.limit > 3600 || x.elapsed < 0 || x.elapsed > x.limit ||
	    (x.replay != 1 && x.replay != 2))
		return 0;
	if (x.elapsed == x.limit &&
	    (strcmp(x.actual, EXPIRED) || strcmp(x.outcome, "unresolved")))
		return 0;
	for (int i = 0; i < 3; i++)
		if (strcmp(desks[i], x.desk[0]) && strcmp(desks[i], x.desk[1]) &&
		    strcmp(desks[i], x.desk[2]))
			return 0;
	if (strcmp(x.outcome, outcomes[0]) && strcmp(x.outcome, outcomes[1]) &&
	    strcmp(x.outcome, outcomes[2]))
		return 0;
	render(&x, canonical);
	return !strcmp(report, canonical);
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
	if (!valid_report(report) && !valid_red_report(report))
		fail("Invalid or incomplete debrief.");
	check_storage(fd);
	close(fd);
}

int main(int argc, char **argv)
{
	char report[REPORT_SIZE];
	if (argc != 3 || (strcmp(argv[1], "new") && strcmp(argv[1], "open"))) {
		fputs("Usage: purple-team new FILE\n"
		      "       purple-team open FILE\n", stderr);
		return 2;
	}
	const char *path = argv[2];
	if (!*path || strpbrk(path, "\r\n\033"))
		fail("Use a local file name.");
	if (!strcmp(argv[1], "new")) {
		struct stat st;
		struct exercise x;
		if (!lstat(path, &st) || errno != ENOENT)
			fail("Choose a new file. Existing records are kept.");
		if (!run(&x)) {
			fputs("Cancelled. No record saved.\n", stderr);
			return 0;
		}
		render(&x, report);
		save(path, report);
	} else {
		reopen(path, report);
	}
	if (fputs(report, stdout) == EOF || fflush(stdout))
		fail("Could not display the debrief.");
	return 0;
}
