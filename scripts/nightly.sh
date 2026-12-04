#!/bin/bash
# The 03:00 local-time run. For each registered client project (or the ones given as
# arguments) it collects GitHub data without AI, then makes one headless Claude
# run inside wiki/ that ingests new raw files and writes the day's report:
#   Mon: Monday plan · Tue–Fri: morning brief · Sat: weekly review + lint
#   1st of the month: also the monthly review · Sun: nothing.
# Claude runs with project settings only (wiki/.claude/settings.json blocks edits
# to raw/ and CLAUDE.md, and blocks Bash and web tools) and no MCP servers, so it
# touches only that client's wiki. Token use per run goes to wiki/state/runs.log.
# Extra sources from wiki/sources.conf: dir and cmd lines are pulled by sources.sh
# (no AI); mcp lines become a fetch step for this run, using only the servers in
# MCP_CONFIG and the tools in MCP_ALLOW (config.sh), written to raw/mcp/<name>/.
# Output of the no-AI collection steps goes into the prompt, so the report can name
# failed sources (a "Sources" section) instead of failing silently in a log.
# Usage: nightly.sh [project dir...]   (default: ~/.config/field-notes/projects)
set -u

here=$(cd "$(dirname "$0")" && pwd)
today=$(date +%F)
dow=$(date +%u)
[ "$dow" = 7 ] && [ $# = 0 ] && { echo "$today: Sunday, nothing to do"; exit 0; }

# Prints the task list for today's run, one numbered step per line.
tasks() {
  local n=2
  echo "1. Ingest: read pages/index.md, then the new raw files listed below, and update the pages they affect, following CLAUDE.md. Append one line to pages/log.md."
  case "$dow" in
    1) echo "$n. Write the Monday plan to pages/reports/daily/$today.md (format: CLAUDE.md, Monday plan)." ;;
    6) echo "$n. Write the weekly review to pages/reports/weekly/$(date +%G-W%V).md (format: CLAUDE.md, Weekly review)."
       n=$((n + 1))
       echo "$n. Run the lint check and write pages/reports/lint/$today.md (CLAUDE.md, Lint)." ;;
    *) echo "$n. Write the morning brief to pages/reports/daily/$today.md (format: CLAUDE.md, Morning brief)." ;;
  esac
  if [ "$(date +%d)" = 01 ]; then
    n=$((n + 1))
    echo "$n. Write the monthly review for $(date -v-1m +%Y-%m) to pages/reports/monthly/$(date -v-1m +%Y-%m).md and update pages/team/performance.md (CLAUDE.md, Monthly review)."
  fi
}

# Runs collection and the Claude run for one project, then records token use.
run_one() {
  local project=$1 wiki="$1/wiki"
  [ -f "$wiki/CLAUDE.md" ] || { echo "$today: skip $project (no wiki/CLAUDE.md)"; return; }
  MODEL=sonnet
  MCP_CONFIG=""
  MCP_ALLOW=""
  . "$wiki/config.sh"
  mkdir -p "$wiki/state"
  local marker="$wiki/state/last-ingest"
  local since
  since=$(cat "$wiki/state/last-run" 2>/dev/null || date -v-1d +%F)

  local pulled
  pulled=$( { bash "$here/collect.sh" "$wiki" "$since"; bash "$here/sources.sh" "$wiki"; } < /dev/null 2>&1 )
  echo "$pulled"
  node "$here/dashboard.mjs" "$wiki" || true

  local new
  if [ -e "$marker" ]; then
    new=$(cd "$wiki" && find raw -type f -newer state/last-ingest | sort)
  else
    new=$(cd "$wiki" && find raw -type f | sort)
  fi
  local started
  started=$(date +%s)

  local fetch="" mcp_flags=(--strict-mcp-config)
  if [ -n "$MCP_CONFIG" ] && [ -f "$wiki/sources.conf" ]; then
    fetch=$(awk -v d="$today" -v s="$since" '$1 == "mcp" { name = $2; $1 = $2 = ""; sub(/^ +/, ""); gsub(/\{since\}/, s); printf "- %s → write to raw/mcp/%s/%s.md: %s\n", name, name, d, $0 }' "$wiki/sources.conf")
  fi
  if [ -n "$fetch" ]; then
    mcp_flags+=(--mcp-config "${MCP_CONFIG/#\~/$HOME}")
    [ -n "$MCP_ALLOW" ] && mcp_flags+=(--allowedTools "$MCP_ALLOW")
    fetch="Before the tasks, fetch these sources with the MCP tools. Read only: never send, post, react, edit, or delete anything. Write each result as short Markdown with links to the originals, then ingest it with the other new files:
$fetch
"
  fi

  local prompt
  prompt="You are the nightly maintainer of this client wiki. Today is $today. Follow CLAUDE.md exactly.

${fetch}Tasks:
$(tasks)

New raw files since the last run:
${new:-(none)}

Collection log (GitHub and dir/cmd sources, before this run):
${pulled:-(empty)}

If any source failed (an error above, or an MCP fetch that fails or needs sign-in), add a
\"Sources\" section at the end of today's report naming each failed source and the fix
(for example: sign in again with /mcp). Leave the section out when everything worked.

Read only what the tasks need. Do not ask questions; nobody is awake. Finish with one line: what you updated."

  local out
  out=$(cd "$wiki" && claude -p "$prompt" --model "$MODEL" \
    --setting-sources project "${mcp_flags[@]}" --permission-mode acceptEdits \
    --no-session-persistence --output-format json < /dev/null 2>&1)

  if echo "$out" | jq -e '.is_error == false' >/dev/null 2>&1; then
    touch -t "$(date -r "$started" +%Y%m%d%H%M.%S)" "$marker"
    echo "$today" > "$wiki/state/last-run"
  fi
  echo "$out" | jq -r --arg d "$today" --arg m "$MODEL" '
    "\($d) model=\($m) turns=\(.num_turns // "?") in=\((.usage.input_tokens // 0) + (.usage.cache_creation_input_tokens // 0))"
    + " cache_read=\(.usage.cache_read_input_tokens // 0) out=\(.usage.output_tokens // 0)"
    + " usd_equiv=\(.total_cost_usd // "?") error=\(if .is_error == null then "?" else .is_error end) | \(.result // "" | gsub("\n"; " ") | .[0:160])"' \
    >> "$wiki/state/runs.log" 2>/dev/null || echo "$today error: $(echo "$out" | head -c 300)" >> "$wiki/state/runs.log"
  tail -1 "$wiki/state/runs.log"
}

if [ $# -gt 0 ]; then
  for p in "$@"; do run_one "$(cd "$p" && pwd)"; done
else
  while IFS= read -r p; do [ -n "$p" ] && run_one "$p"; done < "$HOME/.config/field-notes/projects"
fi
