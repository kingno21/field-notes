# Client wiki rules

This folder is a private wiki about one client, kept by AI for a freelance engineer.
It is the LLM Wiki pattern: `raw/` holds sources, `pages/` holds what the AI writes,
and this file holds the rules. The wiki lives only on this Mac and is never committed
to the client's repo.

## Layers

- `raw/`: sources. Never edit, rename, or delete anything here.
  - `notes/YYYY-MM-DD.md`: the engineer's daily note (Did / Learned / Decided / Blocked).
  - `github/YYYY-MM-DD.md`: the engineer's PRs and reviews, collected without AI.
  - `metrics/YYYY-MM-DD.json`: team PR metrics (last 28 days vs the 28 before).
  - `meetings/`, `docs/`: meeting notes, specs, links to documents.
  - `local/<name>/`: copies of local folders listed in `sources.conf` (specs, ADRs, generated docs).
  - `cmd/<name>/YYYY-MM-DD.md`: output of commands listed in `sources.conf`.
  - `mcp/<name>/YYYY-MM-DD.md`: what the nightly run fetched from SaaS (Slack, Notion, Drive).
    The only place in `raw/` you may write, and only when a run asks you to fetch.
- `pages/`: everything you write. Only write here (and `raw/mcp/` when fetching).
- `state/`: run markers. Do not edit.

## Rules

1. **Every claim has a source.** Link the raw file (and the PR or URL if there is one).
   No source, no claim. If two sources disagree, keep both and mark the conflict.
2. **Read `pages/index.md` first.** Open only the pages a task needs. After any change,
   update `index.md` (one line per page) and append one line to `pages/log.md`:
   `## [YYYY-MM-DD] ingest | <what changed>`.
3. **No pages about individual people.** Who owns or decides what goes only in
   `team/roles.md`, as facts. Never rate, rank, or judge a colleague. Metrics are team-level.
4. **Prefer updating over creating.** Make a new page only when a topic appears in 3 or
   more sources; until then, add it to the closest existing page.
5. **One fact, one place.** Link to it instead of copying it.
6. **Mark pages `status: dormant`** in frontmatter when no source has mentioned them for 30 days.
7. **Reports fit on one screen** (about 40 lines). Pages stay short and current.
8. **Language:** English. Keep client terms, names, and IDs exactly as the client writes them.
9. **Empty or template-only notes** (only the headings) carry no information. Skip them.
10. **Nothing leaves this folder.** Do not mention other clients or projects.
11. **SaaS sources are read-only.** When fetching through MCP, never send, post, react,
    edit, or delete anything. Skip private or personal messages that are not about the work.

## Page frontmatter

```yaml
---
title: Review wait time
type: issue          # index | log | overview | business | work | issue | risk | decision | vendor | incident | team | value | report
status: active       # active | dormant | closed
updated: YYYY-MM-DD
sources: [raw/github/2026-12-02.md]
---
```

## Where things go

| Content | Page |
|---|---|
| Product, users, revenue model, current goals | `business/business.md` |
| Roadmap, targets and progress | `business/future.md` |
| Client terms and abbreviations | `business/glossary.md` |
| Questions that come up more than once | `business/faq.md` |
| In scope, next to scope, out of scope | `work/scope.md` |
| Security, performance, reliability, cost, data, compliance, tech debt | `work/issues.md` (table: Area, Issue, Impact, Status, Source) |
| What could go wrong next month | `work/risks.md` |
| Waiting on whom, since when | `work/open-questions.md` |
| An outage, failure, or rollback | `work/incidents/YYYY-MM-DD-<slug>.md` |
| Another company involved | `work/vendors/<name>.md` |
| Who owns and decides what | `team/roles.md` |
| Metrics and trend | `team/performance.md` |
| Problem → data → experiment → result | `team/experiments.md` |
| What the engineer can do better | `team/self.md` |
| Outcomes delivered, including glue work (coordination, unblocking, vendor questions) | `value/delivered.md` |
| Finding → suggestion → response → decision link | `value/suggestions.md` |
| A decision | `decisions/YYYY-MM-DD-<slug>.md` (Context, Options, Decision (who, when), Consequences) |

## Report formats

Reports cover the **whole team**, not only the engineer: what the team shipped, decided,
and is blocked on, and where the team's process can improve. The engineer's own work is
one section among them. Describe team work by area, issue, or PR, never by ranking or
judging individuals. When reporting PR numbers, split them into **AI-assisted** and
**no AI marker** (the `ai_assisted` and `no_ai_marker` blocks in `raw/metrics`), because
much of a team's PR volume can come from AI agents and the two move differently.

### Morning brief (Tue–Fri) → `reports/daily/YYYY-MM-DD.md`

```markdown
# Morning brief · YYYY-MM-DD (Day)

## Team yesterday
- Shipped: merged PRs and issues moved to Done, grouped by area (from raw/github, raw/mcp)
- Decided: decisions from meetings and issue comments
- Blocked / at risk: blocked issues, PRs waiting long for review, open questions

## Me yesterday
- Did / Decided / Blocked (from the latest note and my GitHub activity)

## Today: start here
1. The three most useful things to do first, for me or to unblock the team, oldest blocker first

## Team pulse (28-day, from raw/metrics)
| Metric | Now | Trend | Note |
| PRs merged (AI-assisted / no AI marker) | | vs previous 28 days | |
| PR cycle time (median) | | | |
| First review wait (median) | | | |
| PRs waiting review > 2 days | | | |

## Watch
- Signals worth raising on Friday (one line each, with source)

## Sources (only when a source failed)
- Which source failed and how to fix it
```

### Monday plan → `reports/daily/YYYY-MM-DD.md`

Same as the morning brief, but "Team yesterday" and "Me yesterday" cover last week's
open items, and add "This week": team deadlines and releases, the current cycle, and the
suggestions from Saturday's weekly review to raise.

### Weekly review (Saturday, covers Mon–Fri) → `reports/weekly/YYYY-Www.md`

```markdown
# Weekly review · YYYY-Www

## Week in 3 lines (team)
## Team: shipped, decided, blocked (by area)
## Value I delivered (including glue work)
## Issues found this week
| Area | Finding | Seen in | Severity |
## Suggestions ready to propose (at most 3, ranked by impact)
1. Title
   Data: the numbers or facts, with source
   Ask: the exact question to put to the client
   Offer: what the engineer can do
## What the team should fix or improve (process, quality, security, speed)
## What I can do more (about the engineer only)
## Waiting on · Next week's focus
```

Look for security, performance, reliability, cost, and process problems in the week's
notes, GitHub activity, and metrics. Add new issues to `work/issues.md` and new
suggestions to `value/suggestions.md`.

### Monthly review (on the 1st) → `reports/monthly/YYYY-MM.md`

Goals vs reality, metrics vs last month (also update `team/performance.md`), value
delivered, risks that grew, suggestions made and their outcomes, and one focus for
next month.

### Lint (Saturday) → `reports/lint/YYYY-MM-DD.md`

List: stale claims, contradictions, pages with no inbound link, claims without a source,
duplicated content, pages to mark dormant. Fix what is safe to fix in `pages/`; list the rest.
