# Setting up field-notes for a client

A step-by-step record of a first real setup, with the problems found and how they were fixed.
Use it as a checklist for each new client. Names and paths are placeholders.

## 1. Install the plugin (once per Mac)

```
/plugin marketplace add /path/to/field-notes
/plugin install field-notes@field-notes
/reload-plugins
```

Check with `claude plugin list`: `field-notes@field-notes` should show `✔ enabled`.

## 2. Allow the 03:00 job to read your projects (macOS)

If client projects live in `~/Desktop`, `~/Documents`, `~/Downloads` or iCloud Drive,
macOS blocks background jobs from reading them. On the first run the job stalled until a
permission prompt was answered, and the first file read failed with `Operation not permitted`.

Fix it once: **System Settings → Privacy & Security → Full Disk Access → add `/bin/bash`**.
Projects outside those folders need nothing.

## 2b. Create the client wiki

Run `/wiki-init` in a session started in the client's folder.

| Client folder looks like | Where `wiki/` goes | Git |
|---|---|---|
| One git repo | `<repo>/wiki/` | `/wiki/` is added to `.git/info/exclude` automatically |
| A workspace holding several repos | `<workspace>/wiki/`, beside the repos | Outside every repo, so nothing to exclude |

Start Claude Code from the same folder that holds `wiki/`. The hooks look for
`./wiki` in the session's project folder, so a session started inside a sub-repo will not find it.

The first `/wiki-init` also installs the 03:00 launchd job (`local.field-notes`).

## 3. Fill in `wiki/config.sh`

```bash
GH_REPOS="owner/repo-a owner/repo-b"
MODEL="sonnet"
REVIEW_BOTS="client-review-gate"
```

| Setting | What to put |
|---|---|
| `GH_REPOS` | Every repo you work in, space-separated. Filled from `origin` only when the folder itself is a repo |
| `REVIEW_BOTS` | The client's own automated reviewers (review gates, custom bots) |

Find automated reviewers before trusting the review-wait metric:

```bash
gh pr list --repo owner/repo --state merged --limit 100 --json author,reviews \
  --jq '[.[] | .author.login as $a | .reviews[] | select(.author.login != $a) | .author.login]
        | group_by(.) | map("\(.[0]) \(length)") | .[]'
```

Any account that is not a person goes in `REVIEW_BOTS`, unless the default list already
covers it (Copilot, Claude, Cursor, Devin, CodeRabbit, Gemini, Sourcery, any `*bot*`).

## 4. Test collection without AI

```bash
bash ~/.config/field-notes/bin/collect.sh /path/to/client/wiki "$(date -v-7d +%F)"
jq '.repos[]' /path/to/client/wiki/raw/metrics/*.json
```

| Check | Looks wrong if |
|---|---|
| `merged` | A round number like 1000 (search cap) |
| `first_review_hours_median` | Near 0: an automated reviewer is being counted |
| Errors | `HTTP 504`: should not happen with paged queries; rerun later |
| Errors | `HTTP 403 secondary rate limit`: too many searches in a short time; wait a few minutes |

Collection can take a few minutes on busy repos. That is fine at 03:00.

## 5. Check the hook

Start or resume a session in the client folder. On the first day you see:

```
No brief for YYYY-MM-DD: the 03:00 run did not write one ...
```

That is expected. The hook leaves `wiki/state/shown-YYYY-MM-DD`; if that file is missing,
the hook did not run (wrong folder, or the plugin was not reloaded).

The hook runs on startup, `/clear`, and resume. The full brief shows once a day;
later sessions get one line.

## 6. Seed the wiki

The first briefs are only as good as what the wiki knows. Two shortcuts that worked well:

**Let the working session write the business page.** A session that has been working in
the client's code already knows a lot. Ask it:

```
Using what you know from our work so far, fill in wiki/pages/business/business.md.
Keep the frontmatter (set `updated:` to today). Sections, short bullets:
What it is · Users · How it makes money · Current goals · My role ·
Team and others · Things I don't know yet.
Only facts you know; mark guesses "(guess)"; cite a file, PR, or "from our conversation".
Roles only, no opinions about people. Do not write in wiki/raw/.
```

Then fix anything marked "(guess)" that you know the answer to.

**Let the working session write the daily note.** Before you stop for the day:

```
Write today's note at wiki/raw/notes/YYYY-MM-DD.md from today's work:
Did / Learned / Decided / Blocked. Only facts from this session, roles not names.
This note is the only file in wiki/raw/ you may write.
```

If the note already exists, the 17:00 reminder does not appear. That is by design.

## 6b. Add more sources (optional)

Edit `wiki/sources.conf` (examples inside the file, details in the README):

| Source | Line to add | Cost |
|---|---|---|
| A local folder of specs or ADRs | `dir specs ./repo-a/docs` | No tokens |
| Generated docs (codegraph, OpenAPI) | `cmd codegraph <command that prints text>` | No tokens |
| Google Drive | `cmd drive rclone cat remote:path/file.md` | No tokens |
| Slack, Notion, Drive through MCP | `mcp slack Messages in #dev since {since}` plus `MCP_CONFIG` and `MCP_ALLOW` in `config.sh` | Tokens every night |

Test `dir` and `cmd` lines without AI:

```bash
bash ~/.config/field-notes/bin/sources.sh /path/to/client/wiki
```

Upgrading an existing wiki from an older version: copy the plugin's `templates/settings.json`
to `wiki/.claude/settings.json` (it lets the run write `raw/mcp/`), copy `templates/sources.conf`
to `wiki/`, and add `MCP_CONFIG=""` and `MCP_ALLOW=""` to `wiki/config.sh`.

## 7. Overnight and next morning

| When | What happens |
|---|---|
| 03:00 | `collect.sh`, then one `claude -p` run per client writes the report |
| Next session | The brief appears |
| Any time | `wiki/state/runs.log` shows tokens and cost per run |

Keep the Mac on (sleep is fine; launchd runs the job on wake). If it was off:

```bash
bash ~/.config/field-notes/bin/nightly.sh /path/to/client
```

## Problems found in the first setup

| Problem | Cause | Fix (now in the plugin) |
|---|---|---|
| Review wait looked like 0.4 h | AI and automation accounts reviewed most PRs within minutes | Default AI reviewer list plus `REVIEW_BOTS` per client |
| Merged count stuck at 300 | `--limit 300` | Paged GraphQL search (GitHub caps a search at 1000) |
| Busy repo's metrics query failed with HTTP 504 | `gh pr list --json reviews` fetches every review in full | Pages of 25 PRs, first 20 reviews each, only needed fields |
| No brief message after restarting | The hook only ran on new sessions; the user resumes sessions | Hook also runs on resume |
| First 03:00 run stalled, `Operation not permitted` | Project in `~/Desktop`, which macOS protects from background jobs | Give `/bin/bash` Full Disk Access; `/wiki-init` now warns |
| Hook not found in a multi-repo workspace | Session started in a sub-repo | Start sessions from the folder holding `wiki/` |

## Before you publish anything from a wiki

The wiki holds client information. Keep it local:

- Never commit `wiki/`; check `git status` in each repo after `/wiki-init`.
- Client repo names and reviewer accounts belong only in that client's `wiki/config.sh`, never in this plugin.
- Check the client's contract before sending their data to an AI service.
