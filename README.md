# field-notes

![field-notes: daily notes, GitHub activity and meeting notes feed a nightly AI run at 03:00, which writes the morning brief, weekly review and monthly review](assets/overview.svg)

A Claude Code plugin that keeps a private, local wiki for each client project.
Every night at 03:00 (your Mac's local time) it turns your notes and GitHub activity into a morning brief,
a weekly review with suggestions, and a monthly review. During work hours it never
calls the AI, so it does not use your working token budget.

## What you get

| When | What appears |
|---|---|
| Tue–Fri morning | **Morning brief**: yesterday, where to start today, team pulse, things to watch |
| Monday morning | **Monday plan**: last week's open items, this week's deadlines, suggestions to raise |
| Monday (from Saturday's run) | **Weekly review**: issues found, up to 3 suggestions ready to send, what you can do more |
| 1st of the month | **Monthly review**: goals vs reality, metrics vs last month, value delivered |
| Weekdays after 17:00 | A one-time reminder to write today's note (no AI) |

The brief shows when you start the first Claude Code session of the day in that project.

## Install

In Claude Code:

```
/plugin marketplace add /path/to/field-notes
/plugin install field-notes@field-notes
/reload-plugins
```

Requires `gh` (logged in), `jq`, and `claude` on the Mac.

**macOS permission:** if your client projects live in `~/Desktop`, `~/Documents`,
`~/Downloads` or iCloud Drive, macOS blocks background jobs from reading them. Give the
03:00 job access once: **System Settings → Privacy & Security → Full Disk Access → add
`/bin/bash`** (press ⌘⇧G in the file picker and type `/bin/bash`). Projects elsewhere,
such as `~/work`, need nothing. `/wiki-init` warns you when a project is in a protected folder.

## Let Claude Code set it up for you

Start Claude Code in the client's folder (the one you normally work in) and paste this prompt.
Claude installs the plugin if needed, creates the wiki, fills the config, checks the data,
and seeds the first pages. It stops and asks before anything it is unsure about.

```
Set up the field-notes plugin for this client project. Follow docs/SETUP.md in
https://github.com/kingno21/field-notes (or the local copy if the plugin is installed).

1. If `claude plugin list` does not show field-notes@field-notes as enabled, tell me
   the /plugin commands to run and wait for me.
2. Decide where wiki/ goes: in this folder if it is a git repo, or beside the repos if
   this folder is a workspace holding several repos. Tell me the path before creating it.
3. Run the plugin's scripts/init.sh with this folder. Confirm wiki/ is not tracked by any
   git repo here (git status in each repo).
4. Set GH_REPOS in wiki/config.sh to every GitHub repo under this folder (from each
   repo's origin remote). Show me the list.
5. Find automated reviewers: for each repo, list reviewer logins on the last 100 merged PRs.
   Put accounts that are clearly not people, and not already covered by the default list,
   in REVIEW_BOTS. Show me the list and ask before saving it.
6. Run collect.sh for the last 7 days and show me the metrics. Flag anything that looks
   wrong (review wait near 0, a round merged count, errors).
7. Fill wiki/pages/business/business.md from what you know of this project (README,
   docs, code, our conversation). Short bullets; mark guesses "(guess)"; cite sources;
   roles only, no opinions about people; never write in wiki/raw/.
8. Finish with a short table: what was set up, what I should check, and what happens tonight.

Do not commit anything to the client's repos.
```

Afterwards, check the business page for wrong guesses. Before you stop each day, ask the
same session to "write today's note" (see [docs/SETUP.md](docs/SETUP.md#6-seed-the-wiki)).

## Set up a client project by hand

For a full checklist with checks and known problems, see [docs/SETUP.md](docs/SETUP.md).

1. Start a Claude Code session in the client's project folder.
2. Run `/wiki-init`. It:
   - creates `wiki/` with the whole layout below,
   - adds `/wiki/` to `.git/info/exclude`, so the wiki is never committed to the client's repo,
   - writes `GH_REPOS` in `wiki/config.sh` from the project's GitHub remote,
   - registers the project in `~/.config/field-notes/projects`,
   - installs the 03:00 launchd job (first time only).
3. Check `wiki/config.sh`:
   ```bash
   GH_REPOS="owner/repo other-owner/other-repo"
   MODEL="sonnet"
   REVIEW_BOTS="our-review-gate"
   ```
   `REVIEW_BOTS` lists the client's own automated reviewers, so their reviews are not
   counted as human review. Common AI reviewers (Copilot, Claude, Cursor, Devin,
   CodeRabbit, Gemini, Sourcery, any `*bot*`) are skipped already.
4. Write what you already know about the client in `wiki/pages/business/business.md`.

Running `/wiki-init` again never overwrites your files. It only refreshes the nightly scripts.

**Before you start:** check that the client's contract allows their data to be sent to Claude.

## Daily use

| Do | How |
|---|---|
| See today's brief | Start a session in the project, or run `/brief` |
| See team performance | `/dashboard`, or ask "how is the team doing?": a local chart page with team numbers and your own beside them (no AI tokens) |
| Get the latest data now | `/refresh`: re-fetches all non-AI data (GitHub, metrics, `dir`/`cmd` sources) and rebuilds derived outputs such as the dashboard. Opens nothing; then use `/dashboard`. No AI tokens; meetings and Linear stay on the 03:00 run |
| Ask about the client | "What's waiting on the vendor?", "Brief me for the client sync" |
| Write your note | Fill in `wiki/raw/notes/YYYY-MM-DD.md` (Did / Learned / Decided / Blocked), or ask Claude: "write my daily note: …" |
| Add a one-off source | Put meeting notes in `wiki/raw/meetings/` and specs or links in `wiki/raw/docs/`, or tell Claude "add this to the wiki: …" |
| Add a source to pull every night | Add a line to `wiki/sources.conf` (below), or tell Claude "pull Slack #dev into the wiki every night" |

The more notes and sources you add, the better the briefs get.

## Add sources: local folders, commands, Slack, Notion, Drive

`wiki/sources.conf` lists extra sources, one per line: `<type> <name> <value>`.
They are pulled every night before the AI run.

```
dir  specs      ~/path/to/client/docs/specs
dir  adr        ./repo-a/docs/adr
cmd  codegraph  codegraph status
cmd  drive      rclone cat client-drive:Notes/weekly.md
mcp  slack      Messages in #dev and #release since {since}: decisions, incidents, questions to me
mcp  notion     Pages in the "Project" space edited since {since}: specs and meeting notes
```

| Type | What it does | Lands in | Uses AI? |
|---|---|---|---|
| `dir` | Copies text files (md, txt, json, yaml, csv, html…, up to 200 KB) that changed since the last run | `raw/local/<name>/` | No |
| `cmd` | Runs a command from the folder that holds `wiki/` and saves its output. Use it for generated docs (codegraph, OpenAPI), CLI exports, `rclone` for Google Drive | `raw/cmd/<name>/<date>.md` | No |
| `mcp` | The 03:00 AI run reads a SaaS through an MCP server (Slack, Notion, Google Drive…) with your request. `{since}` becomes the last run's date | `raw/mcp/<name>/<date>.md` | Yes |

**`mcp` sources need two settings** in `wiki/config.sh`, because the nightly run turns off
every MCP server unless you name it:

```bash
MCP_CONFIG="~/.config/field-notes/mcp/client-a.json"   # only the servers this client needs
MCP_ALLOW="mcp__slack__slack_read_channel,mcp__notion__notion-search"   # only read tools
```

- `MCP_CONFIG` is a normal MCP config file (`{"mcpServers": {...}}`), the same format as `.mcp.json`.
- `MCP_ALLOW` lists the tools the run may call. List **read** tools only. The run is also told
  never to send, post, react, edit or delete, but a tight list is the real guard.
- Use a read-only token for each SaaS where you can.
- `mcp` sources cost tokens every night; `dir` and `cmd` do not. Prefer `cmd` with a CLI export
  when one exists.
- Connectors you use on claude.ai are not available to the nightly run; it needs its own MCP server entry.

## Wiki layout

```
<client project>/wiki/
├── CLAUDE.md                 rules and report formats the AI follows
├── config.sh                 GH_REPOS, MODEL, REVIEW_BOTS, MCP_CONFIG, MCP_ALLOW
├── sources.conf              extra sources pulled every night (dir, cmd, mcp)
├── .claude/settings.json     blocks AI edits to raw/ and shell/web tools
├── raw/                      sources; the AI never edits these
│   ├── notes/YYYY-MM-DD.md       your daily note
│   ├── github/YYYY-MM-DD.md      your PRs and reviews (collected without AI)
│   ├── metrics/YYYY-MM-DD.json   team PR metrics, 28 days vs the 28 before
│   ├── meetings/
│   ├── docs/
│   ├── local/<name>/            copies of dir sources
│   ├── cmd/<name>/              output of cmd sources
│   └── mcp/<name>/              what the AI fetched from SaaS (the only raw/ folder it may write)
├── pages/                    written by AI, reviewed by you
│   ├── index.md  log.md  overview.md
│   ├── business/   business, future, glossary, faq
│   ├── work/       scope, issues, risks, open-questions, incidents/, vendors/
│   ├── team/       roles, performance, experiments, self
│   ├── value/      delivered, suggestions
│   ├── decisions/  one file per decision
│   └── reports/    daily/, weekly/, monthly/, lint/
└── state/                    run markers and runs.log (token use per run)
```

## How the nightly run works

`~/.config/field-notes/bin/nightly.sh` runs at 03:00 Mac local time for each registered project:

1. `collect.sh` fetches your PRs and reviews and the team PR metrics with `gh`. No AI.
   `sources.sh` pulls the `dir` and `cmd` sources from `sources.conf`. No AI.
2. One headless `claude -p` run inside `wiki/` ingests new raw files and writes the day's report.
   - Runs with project settings only, and with no MCP servers unless `mcp` sources and `MCP_CONFIG` are set.
   - Fetches `mcp` sources first, read-only, into `raw/mcp/`.
   - Cannot edit `raw/`, `CLAUDE.md` or `config.sh`, and cannot use the shell or the web.
3. Token use is appended to `wiki/state/runs.log`.

| Day | Report |
|---|---|
| Mon | Monday plan |
| Tue–Fri | Morning brief |
| Sat | Weekly review + lint (wiki health check) |
| 1st of month | + Monthly review |
| Sun | Nothing |

Team metrics are PR-based: median time from open to merge, median wait for the first
human review (bot and Copilot reviews are excluded), and PRs waiting over 2 days.

## Cost

A test run on a small wiki used about 16k new input tokens, 98k cached tokens, and
5k output tokens: about **$0.13 at API prices**. Expect roughly **$4–5 per client per
month**, more for busy clients with long notes. On a Claude subscription it counts
toward your usage limits instead. Check real numbers in `wiki/state/runs.log`.

## Commands

```bash
# Make today's brief now if the 03:00 run was missed (uses tokens)
bash ~/.config/field-notes/bin/nightly.sh "/path/to/client/project"

# Token use per run
cat /path/to/client/project/wiki/state/runs.log

# Nightly job log
tail ~/Library/Logs/field-notes.log

# Is the schedule loaded?
launchctl print gui/$(id -u)/local.field-notes | head
```

## Troubleshooting

| Symptom | Cause and fix |
|---|---|
| `Operation not permitted` in `~/Library/Logs/field-notes.log` | macOS blocked the job from a protected folder (Desktop, Documents, Downloads, iCloud). Give `/bin/bash` Full Disk Access (see Install). |
| "No brief for today" | The Mac was off at 03:00 (a sleeping Mac runs the job on wake). Run `nightly.sh` by hand, or wait for tomorrow. |
| GitHub sections are empty | `GH_REPOS` in `wiki/config.sh` is empty or wrong, or `gh` is not logged in. |
| `HTTP 403 ... secondary rate limit` in the log | Too many GitHub searches in a short time. It clears in a few minutes. |
| Changes to `scripts/nightly.sh` have no effect | launchd runs the copies in `~/.config/field-notes/bin/`. Run `/wiki-init` again to refresh them. |
| `/wiki-init` says "STOP" | The project already has a `wiki/` folder that is not this plugin's. Rename one of them. |

## Uninstall

```bash
launchctl bootout gui/$(id -u)/local.field-notes
rm ~/Library/LaunchAgents/local.field-notes.plist
rm -r ~/.config/field-notes
```

Then in Claude Code: `/plugin uninstall field-notes@field-notes`.
Each project's `wiki/` folder stays; delete it yourself if you no longer need it.

## Plugin files

```
field-notes/
├── .claude-plugin/   plugin.json, marketplace.json
├── hooks/hooks.json  SessionStart → session-start.sh, Stop → stop.sh
├── commands/         wiki-init.md, brief.md, dashboard.md, refresh.md
├── skills/           wiki-keeper/SKILL.md, team-dashboard/SKILL.md
├── scripts/          init.sh, install-schedule.sh, session-start.sh, stop.sh, collect.sh, sources.sh, nightly.sh, dashboard.mjs
└── templates/        CLAUDE.md, settings.json, config.sh, sources.conf (copied into each wiki/)
```
