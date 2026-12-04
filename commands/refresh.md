---
description: Re-fetch all non-AI data (GitHub, metrics, dir/cmd sources) now and rebuild derived outputs; no AI tokens
allowed-tools: Bash(bash:*)
---
!`bash "${CLAUDE_PLUGIN_ROOT}/scripts/refresh.sh" wiki`

Tell the user in at most 3 lines what was refreshed (from the lines above) and that meetings and Linear were not re-fetched (they use AI and run at 03:00). "0 file(s)" for a dir source means nothing changed since the last pull, not that it is missing. If a line shows an error or "not found", say which source failed. Mention `/dashboard` to view the result.
