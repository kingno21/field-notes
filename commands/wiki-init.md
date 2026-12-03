---
description: Create ./wiki for this client project, keep it out of git, and register it for the 03:00 run
allowed-tools: Bash(bash:*)
---
!`bash "${CLAUDE_PLUGIN_ROOT}/scripts/init.sh" "$(pwd)"`

Report the result above to the user in at most 5 short lines. Then ask them to set `GH_REPOS` in `wiki/config.sh` if it is empty, and to fill `wiki/pages/business/business.md` with what they already know.
