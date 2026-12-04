#!/bin/bash
# Collects GitHub data for one client wiki without any AI call, so the nightly
# AI run only reads small files. Usage: collect.sh <wiki dir> <since YYYY-MM-DD>
# Writes raw/github/<today>.md (team merges plus your PRs and reviews since <since>) and
# raw/metrics/<today>.json (team PR metrics, last 28 days vs the 28 before).
# Only repos listed in GH_REPOS (wiki/config.sh) are queried, so one client's
# data never mixes with another's. Dates use the Mac's local time zone.
# Reviews by AI and automation accounts are not counted as human review: a default
# list of common AI reviewers, plus REVIEW_BOTS (space-separated logins) from config.sh.
set -u

wiki=$1
since=$2
today=$(date +%F)
GH_REPOS=""
REVIEW_BOTS=""
. "$wiki/config.sh"
bots="bot|copilot|^claude$|^cursor$|devin|coderabbit|gemini-code-assist|sourcery"
for b in $REVIEW_BOTS; do bots="$bots|^$b\$"; done
[ -n "$GH_REPOS" ] || { echo "collect: GH_REPOS empty in $wiki/config.sh, skipping GitHub"; exit 0; }
mkdir -p "$wiki/raw/github" "$wiki/raw/metrics"

# Prints a Markdown section for one repo: the whole team's PRs merged on or after
# $since (titles and links, no authors), then your authored and reviewed PRs.
activity() {
  local repo=$1
  printf '## %s\n\n### Team: merged\n' "$repo"
  gh search prs --repo "$repo" --merged ">=$since" --limit 100 \
    --json number,title,url --jq '.[] | "- #\(.number) \(.title) \(.url)"'
  printf '\n### Authored by me\n'
  gh search prs --repo "$repo" --author @me --updated ">=$since" --limit 50 \
    --json number,title,state,url --jq '.[] | "- #\(.number) [\(.state)] \(.title) \(.url)"'
  printf '\n### Reviewed by me\n'
  gh search prs --repo "$repo" --reviewed-by @me --updated ">=$since" --limit 50 \
    --json number,title,state,url --jq '.[] | "- #\(.number) [\(.state)] \(.title) \(.url)"'
  printf '\n'
}

# Prints JSON PR metrics for one repo merged in a search window: count, median
# hours from open to merge, median hours from open to the first human review by
# someone else (AI and bot reviews would make the wait look like zero).
# Uses GraphQL search in pages of 25 with only the review fields it needs, because
# `gh pr list --json reviews` times out (HTTP 504) on busy repos. GitHub search
# returns at most 1000 PRs per window, and only the first 20 reviews of each PR.
# An optional third argument narrows the search, e.g. "author:@me" for your own PRs.
# Each window is also split into ai_assisted (bot author, Claude Code or Devin-session
# attribution in the body, or an agent branch prefix) and no_ai_marker (everything else;
# people can use AI without a trace, so it is not called "human"). Devin and Codex review
# badges in PR bodies are not counted: they mark reviews, not authorship.
window() {
  local repo=$1 range=$2 extra=${3:-}
  gh api graphql --paginate -F q="repo:$repo is:pr is:merged merged:$range $extra" -f query='
    query($q: String!, $endCursor: String) {
      search(query: $q, type: ISSUE, first: 25, after: $endCursor) {
        pageInfo { hasNextPage endCursor }
        nodes { ... on PullRequest { createdAt mergedAt headRefName body author { login __typename }
          reviews(first: 20) { nodes { author { login } submittedAt } } } }
      }
    }' --jq '.data.search.nodes[] | .reviews = .reviews.nodes' |
  jq -s --arg bots "$bots" '
    def median: sort | if length == 0 then null
      elif length % 2 == 1 then .[length / 2 | floor]
      else (.[length / 2 - 1] + .[length / 2]) / 2 end | if . then (. * 10 | round) / 10 else . end;
    def hours(a; b): ((b | fromdate) - (a | fromdate)) / 3600;
    def ai: (.author.__typename == "Bot")
      or ((.body // "") | test("Generated with \\[Claude Code\\]|claude\\.com/claude-code|Co-Authored-By: Claude|app\\.devin\\.ai/sessions"; "i"))
      or ((.headRefName // "") | test("^(claude|devin|codex|cursor)/"; "i"));
    def stats: {
      merged: length,
      cycle_hours_median: [.[] | hours(.createdAt; .mergedAt)] | median,
      first_review_hours_median: [.[] | .author.login as $me | .createdAt as $c
        | [.reviews[] | select(.author != null) | select(.author.login != $me and (.author.login | test($bots; "i") | not)) | .submittedAt] | min
        | select(.) | hours($c; .)] | median
    };
    stats + { ai_assisted: (map(select(ai)) | stats), no_ai_marker: (map(select(ai | not)) | stats) }'
}

# Prints JSON for one repo: the last 28 days, the 28 days before, and open
# non-draft PRs that have waited more than 2 days without any review. The "me"
# block holds the same numbers for your own PRs plus how many merged PRs you
# reviewed, so you can compare yourself with the team without ranking anyone else.
metrics() {
  local repo=$1
  local d28 d56 d2
  d28=$(date -v-28d +%F); d56=$(date -v-56d +%F); d2=$(date -v-2d +%FT%T%z)
  jq -n --arg repo "$repo" \
    --argjson now "$(window "$repo" ">=$d28")" \
    --argjson prev "$(window "$repo" "$d56..$d28")" \
    --argjson waiting "$(gh pr list --repo "$repo" --state open --limit 200 --json isDraft,createdAt,reviews \
        --jq "[.[] | select((.isDraft | not) and (.reviews | length == 0) and (.createdAt < \"$(date -u -v-2d +%FT%TZ)\"))] | length")" \
    --argjson me_now "$(window "$repo" ">=$d28" "author:@me")" \
    --argjson me_prev "$(window "$repo" "$d56..$d28" "author:@me")" \
    --argjson reviewed "$(gh api graphql -F q="repo:$repo is:pr is:merged merged:>=$d28 reviewed-by:@me -author:@me" \
        -f query='query($q: String!) { search(query: $q, type: ISSUE, first: 1) { issueCount } }' --jq '.data.search.issueCount')" \
    '{repo: $repo, last_28d: $now, previous_28d: $prev, open_prs_waiting_review_over_2d: $waiting,
      me: {last_28d: $me_now, previous_28d: $me_prev, reviewed_merged_prs_28d: $reviewed}}'
}

{
  printf '# GitHub activity since %s\n\n' "$since"
  for r in $GH_REPOS; do activity "$r"; done
} > "$wiki/raw/github/$today.md"

{
  for r in $GH_REPOS; do metrics "$r"; done
} | jq -s --arg date "$today" '{date: $date, note: "PR-based proxies for DORA lead time and review wait", repos: .}' \
  > "$wiki/raw/metrics/$today.json"

echo "collect: wrote raw/github/$today.md and raw/metrics/$today.json"
