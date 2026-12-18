// SPDX-License-Identifier: GPL-2.0-only
#ifndef ESPRESSO_REPORTS_H
#define ESPRESSO_REPORTS_H

#define TITLE "ESPRESSO / PURPLE TEAM 14                         "
#define REPORT_SIZE 1536
#define MAXMV 5

extern const char *const desks[3];
extern const char *const outcomes[3];

/* Leave room for the label and result tag on an 80-column console. */
typedef char Field[57];
struct move {
	int principle, result;
	Field note;
};
struct drill {
	Field objective, replaynote;
	char boundary[6];
	int limit, nmoves, outcome, replay;
	struct move mv[MAXMV];
};

int bent_move(const struct drill *x);
int render_red_report(const struct drill *x, char *report);
int valid_red_report(const char *report);

#endif
