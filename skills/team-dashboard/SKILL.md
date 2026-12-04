---
name: team-dashboard
description: Use in a project that has ./wiki when the user asks to see team performance, their own performance in the team, delivery speed, review wait, PR trends, or "the dashboard". Builds and opens a local HTML dashboard from the wiki's metrics without spending AI tokens on the numbers.
---

# Team dashboard

0. If the user asks for fresh or latest numbers ("refresh", "re-fetch", "now"), first fetch
   new data (no AI tokens, about 2 minutes on busy repos):
   `bash "${CLAUDE_PLUGIN_ROOT}/scripts/refresh.sh" wiki` (this also rebuilds the dashboard, so
   skip step 1 and go to step 2)
   Otherwise use the data from the last 03:00 run, and say how old it is.
1. Build it (no AI needed; the script reads `wiki/raw/metrics/*.json`):
   `node "${CLAUDE_PLUGIN_ROOT}/scripts/dashboard.mjs" wiki`
2. Open it for the user: `open wiki/pages/reports/dashboard.html`
3. Reply in at most 5 lines: the biggest team change (good or bad) and the biggest change in
   the user's own numbers, each with its value and the comparison. Read the latest file in
   `wiki/raw/metrics/` for this; do not re-read the whole wiki.

What it shows, per repo:
- **Team**: PRs merged, open → merge median, first human review wait median (last 28 days vs
  the 28 before), and open PRs waiting review over 2 days.
- **Me in the team**: the same numbers for the user's own PRs, their share of merged PRs, and how
  many teammates' merged PRs they reviewed.
- **Over time**: one point per nightly collection, team solid, me dashed, on one scale from zero.

Rules: never compute, show, or comment on another named person's numbers; the team is shown
only as a whole. If the "me" numbers are missing, say they appear after the next nightly run
(or after `bash ~/.config/field-notes/bin/collect.sh wiki <date>`).
