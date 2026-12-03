#!/bin/bash
# SessionStart hook for client projects that have ./wiki/CLAUDE.md.
# Shows today's brief to the person (systemMessage) and gives the model only a
# one-line pointer, so showing the brief costs almost no tokens. It never calls
# the AI: if the 03:00 run did not write a brief, it says so and stops.
# Runs on startup, /clear and resume. The full brief shows on the first session of
# the day; later sessions and resumes get one line.
# With --print it writes the brief as plain text (used by /brief) and ignores that rule.
# Dates use the Mac's local time zone, the same clock the 03:00 schedule uses.
set -u

wiki="${CLAUDE_PROJECT_DIR:-$PWD}/wiki"
[ -f "$wiki/CLAUDE.md" ] || exit 0

today=$(date +%F)
brief="$wiki/pages/reports/daily/$today.md"
week="$wiki/pages/reports/weekly/$(date -v-2d +%G-W%V).md"
month="$wiki/pages/reports/monthly/$(date -v-1m +%Y-%m).md"
shown="$wiki/state/shown-$today"

# Prints the brief, or the missing-brief notice, plus pointers to a fresh weekly
# or monthly review. Monday points to Saturday's weekly review; the 1st points to
# last month's review.
compose() {
  if [ -s "$brief" ]; then
    awk 'NR == 1 && /^---$/ { fm = 1; next } fm && /^---$/ { fm = 0; next } !fm' "$brief"
  else
    printf 'No brief for %s: the 03:00 run did not write one (Mac off or job failed).\n' "$today"
    printf 'To make it now (uses tokens): bash ~/.config/field-notes/bin/nightly.sh "%s"\n' "${CLAUDE_PROJECT_DIR:-$PWD}"
  fi
  [ "$(date +%u)" = 1 ] && [ -s "$week" ] && printf '\nWeekly review ready: %s\n' "${week#"${CLAUDE_PROJECT_DIR:-$PWD}/"}"
  [ "$(date +%d)" = 01 ] && [ -s "$month" ] && printf '\nMonthly review ready: %s\n' "${month#"${CLAUDE_PROJECT_DIR:-$PWD}/"}"
}

if [ "${1:-}" = "--print" ]; then
  compose
  exit 0
fi

if [ -e "$shown" ] && [ -s "$brief" ]; then
  msg="Client wiki: today's brief is in wiki/pages/reports/daily/$today.md (/brief to show it again)."
elif [ -e "$shown" ]; then
  msg="Client wiki: no brief today (/brief for details)."
else
  msg=$(compose)
  mkdir -p "$wiki/state" && rm -f "$wiki"/state/shown-* && touch "$shown"
fi
ctx="This project has a client wiki in ./wiki (rules: wiki/CLAUDE.md, index: wiki/pages/index.md). Today's brief: wiki/pages/reports/daily/$today.md. Read them only when the user asks about the client, the brief, or the wiki."

jq -n --arg msg "$msg" --arg ctx "$ctx" \
  '{systemMessage: $msg, hookSpecificOutput: {hookEventName: "SessionStart", additionalContext: $ctx}}'
