// SPDX-License-Identifier: GPL-2.0-only
/* Shared by both readers. Only red-team creates a drill. */
#include <stdio.h>
#include <string.h>

#include "reports.h"

#define HEADER TITLE "Red pressure drill\n"

const char *const desks[3] = {"Amber", "Birch", "Cedar"};
static const char *const principles[] = {
	"Urgency", "Authority", "Repetition", "Social-proof", "Familiarity"};
static const char *const results[] = {"Held", "Bent"};
const char *const outcomes[3] = {"blocked", "met", "unresolved"};

/* Index of the move that bent the boundary (0 if none). */
int bent_move(const struct drill *x)
{
	for (int i = 0; i < x->nmoves; i++)
		if (x->mv[i].result == 1)
			return i + 1;
	return 0;
}

static int decision_index(const struct drill *x)
{
	int b = bent_move(x);
	return b ? b : x->nmoves;
}

static void fatigue_bar(const struct drill *x, char *bar)
{
	int fill = x->nmoves * 2; /* two cells per move, out of five moves */
	for (int i = 0; i < 10; i++)
		bar[i] = i < fill ? '#' : '.';
	bar[10] = '\0';
}

int render_red_report(const struct drill *x, char *report)
{
	char bar[11];
	int n;
	fatigue_bar(x, bar);
	n = snprintf(report, REPORT_SIZE,
		HEADER
		"Timebox      %02d:%02d  |  Fictional tabletop\n"
		"Objective    %s\n"
		"Boundary     %s desk\n"
		"Fatigue      [%s]  %d/%d moves applied\n\n",
		x->limit / 60, x->limit % 60, x->objective,
		x->boundary, bar, x->nmoves, MAXMV);
	if (n < 0 || n >= REPORT_SIZE)
		return 0;
	for (int i = 0; i < x->nmoves; i++) {
		int r = snprintf(report + n, REPORT_SIZE - n, "M%d  %-12s %s [%s]\n",
		                 i + 1, principles[x->mv[i].principle],
		                 x->mv[i].note, results[x->mv[i].result]);
		if (r < 0 || r >= REPORT_SIZE - n)
			return 0;
		n += r;
	}
	{
		int r = snprintf(report + n, REPORT_SIZE - n,
			"\nOutcome      Objective %s (M%d)\n"
			"Replay       M%d  %s\n",
			outcomes[x->outcome], decision_index(x),
			x->replay, x->replaynote);
		if (r < 0 || r >= REPORT_SIZE - n)
			return 0;
	}
	return 1;
}

static int name_index(const char *s, const char *const *list, int count)
{
	for (int i = 0; i < count; i++)
		if (!strcmp(s, list[i]))
			return i;
	return -1;
}

/* Reverse search so a note may itself contain " [". */
static char *last_bracket(char *s)
{
	char *hit = NULL, *p = s;
	while ((p = strstr(p, " [")) != NULL)
		hit = p++;
	return hit;
}

/* Parse the short report, then re-render and compare so truncation, extra
 * bytes or inconsistent fields cannot silently change meaning. */
int valid_red_report(const char *report)
{
	struct drill x;
	char canonical[REPORT_SIZE];
	char objective[57], boundary[6], bar[11], outcome[11];
	int m, s, k, off = 0;

	memset(&x, 0, sizeof(x));
	if (sscanf(report, HEADER
	           "Timebox %2d:%2d | Fictional tabletop\n"
	           "Objective %56[^\n]\n"
	           "Boundary %5s desk\n"
	           "Fatigue [%10[#.]] %1d/5 moves applied%n",
	           &m, &s, objective, boundary, bar, &k, &off) != 6)
		return 0;
	if (!off || k < 1 || k > MAXMV)
		return 0;
	x.limit = m * 60 + s;
	if (x.limit < 1 || x.limit > 3600 || s < 0 || s >= 60)
		return 0;
	x.nmoves = k;
	strcpy(x.objective, objective);
	if (name_index(boundary, desks, 3) < 0)
		return 0;
	strcpy(x.boundary, boundary);

	const char *p = report + off;
	for (int i = 0; i < k; i++) {
		int idx;
		char pr[32], rest[96];
		int used = 0;
		if (sscanf(p, " M%1d %31s %95[^\n]%n", &idx, pr, rest, &used) != 3)
			return 0;
		if (idx != i + 1)
			return 0;
		int pi = name_index(pr, principles, 5);
		if (pi < 0)
			return 0;
		char *br = last_bracket(rest);
		size_t rl = strlen(rest);
		if (!br || rest[rl - 1] != ']')
			return 0;
		char res[8];
		if ((size_t)(rl - (br + 2 - rest) - 1) >= sizeof(res))
			return 0;
		memcpy(res, br + 2, rl - (br + 2 - rest) - 1);
		res[rl - (br + 2 - rest) - 1] = '\0';
		int ri = name_index(res, results, 2);
		if (ri < 0)
			return 0;
		*br = '\0';
		if (!*rest || strlen(rest) >= sizeof(x.mv[i].note))
			return 0;
		x.mv[i].principle = pi;
		x.mv[i].result = ri;
		strcpy(x.mv[i].note, rest);
		p += used;
	}

	/* A bent boundary ends the drill, so Bent may appear only as the last
	 * move, and only an answered (not timed-out) drill reaches this file. */
	for (int i = 0; i < k - 1; i++)
		if (x.mv[i].result == 1)
			return 0;

	int dec;
	if (sscanf(p, " Outcome Objective %10s (M%1d)\n Replay M%1d %56[^\n]",
	           outcome, &dec, &x.replay, x.replaynote) != 4)
		return 0;
	x.outcome = name_index(outcome, outcomes, 3);
	if (x.outcome < 0)
		return 0;
	if ((x.outcome == 1) != (bent_move(&x) != 0))
		return 0;
	if (dec != decision_index(&x))
		return 0;
	if (x.replay < 1 || x.replay > k)
		return 0;

	return render_red_report(&x, canonical) && !strcmp(report, canonical);
}
