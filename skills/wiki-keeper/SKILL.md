---
name: wiki-keeper
description: Use in a project that has ./wiki/CLAUDE.md when the user asks about the client, the business, today's brief, the weekly review, team performance, open questions, suggestions, a meeting brief ("brief me for the sync"), or asks to add something to the wiki or write their daily note.
---

# Wiki keeper

The project's client wiki is in `./wiki`. Its rules are in `wiki/CLAUDE.md`: read that file first and follow it. Then read `wiki/pages/index.md` and open only the pages you need.

The nightly 03:00 run does the heavy work. During the day, keep token use small: answer from existing pages and reports, and do not re-ingest `raw/` unless the user asks.

## What the user may ask

- **Questions about the client or the week:** answer from `wiki/pages/`, citing the page and its sources.
- **"Write my daily note" or a note in their own words:** write it to `wiki/raw/notes/YYYY-MM-DD.md` (local date) as Did / Learned / Decided / Blocked. Use only what the user said. Apart from new files in `raw/docs/`, this is the only file in `raw/` you may write.
- **Add a resource** ("add this doc", "watch this folder", "pull Slack #dev"): for a one-off file or pasted text, save it as a new file in `wiki/raw/docs/` (never change existing ones). For something to pull every night, add a line to `wiki/sources.conf` (`dir`, `cmd`, or `mcp`; the file explains each) and show the user the line. For `mcp`, remind them to set `MCP_CONFIG` and `MCP_ALLOW` in `wiki/config.sh`.
- **Add a decision, risk, issue, or suggestion:** write it to the page listed in "Where things go" in `wiki/CLAUDE.md`, with the source, and update `index.md` and `log.md`.
- **Meeting brief:** one screen with pending decisions, questions to ask, suggestions ready to raise (from `value/suggestions.md` and the latest weekly review), what was delivered since the last meeting, and open questions waiting on the client.

## Never

- Edit or delete existing files in `wiki/raw/`.
- Write pages about individual people, or rate colleagues.
- Copy wiki content into the client's repo, commits, PRs, or messages unless the user asks.
