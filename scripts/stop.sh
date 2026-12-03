#!/bin/bash
# Stop hook: the end-of-day note prompt. On weekdays after 17:00 JST, in a project
# with ./wiki, if today's note does not exist yet, it creates the note from the
# template and tells the person once. Creating the file is what stops the reminder
# from repeating. Plain text only: no AI call, no tokens.
set -u
export TZ=Asia/Tokyo

wiki="${CLAUDE_PROJECT_DIR:-$PWD}/wiki"
[ -f "$wiki/CLAUDE.md" ] || exit 0
[ "$(date +%u)" -le 5 ] || exit 0
[ "$(date +%H)" -ge 17 ] || exit 0

today=$(date +%F)
note="$wiki/raw/notes/$today.md"
[ -e "$note" ] && exit 0

mkdir -p "$wiki/raw/notes"
printf '# %s\n\n- Did:\n- Learned:\n- Decided:\n- Blocked / waiting:\n' "$today" > "$note"

jq -n --arg msg "End of day: fill in wiki/raw/notes/$today.md (about 2 minutes). The 03:00 run turns it into tomorrow's brief." \
  '{systemMessage: $msg}'
