#!/bin/bash
# /refresh: re-fetches every no-AI data source for one wiki now (GitHub activity and
# metrics, dir and cmd sources), then rebuilds everything derived from that data. It opens
# nothing: views such as /dashboard show the result. mcp sources (meetings, Linear) need
# the AI and stay on the 03:00 run. To give a new feature fresh data, add its rebuild step
# under "Derived outputs" below. One script keeps the slash command free of shell
# substitutions, which Claude Code's permission check refuses in commands.
# Usage: refresh.sh <wiki dir>
set -u
here=$(cd "$(dirname "$0")" && pwd)
wiki=$1

bash "$here/collect.sh" "$wiki" "$(date +%F)"
bash "$here/sources.sh" "$wiki"

# Derived outputs
node "$here/dashboard.mjs" "$wiki"
