#!/bin/bash
# /wiki-init: creates the whole wiki layout in one client project, keeps it out of
# the client's git, registers the project for the 03:00 run, and installs that
# schedule if it is missing. Usage: init.sh <project dir>
# Safe to run again: it never overwrites an existing file, and a rerun refreshes
# the nightly scripts that launchd runs.
set -eu

project=$(cd "$1" && pwd)
root=$(cd "$(dirname "$0")/.." && pwd)
wiki="$project/wiki"
home_cfg="$HOME/.config/field-notes"

if [ -d "$wiki" ] && [ ! -f "$wiki/CLAUDE.md" ]; then
  echo "STOP: $wiki already exists and is not a field-notes wiki. Nothing was changed."
  exit 1
fi

# Writes a seed page with frontmatter unless the file already exists.
# Usage: page <path under pages/> <title> <type>
page() {
  local f="$wiki/pages/$1"
  [ -e "$f" ] && return 0
  printf -- '---\ntitle: %s\ntype: %s\nstatus: active\nupdated: %s\nsources: []\n---\n\n# %s\n' \
    "$2" "$3" "$(date +%F)" "$2" > "$f"
}

# Copies a template file into the wiki unless it already exists.
copy() {
  [ -e "$wiki/$2" ] || cp "$root/templates/$1" "$wiki/$2"
}

# Prints the GitHub owner/repo of the project's origin remote, or nothing.
detect_repo() {
  git -C "$project" remote get-url origin 2>/dev/null |
    sed -E 's#^(git@github\.com:|https://github\.com/)##; s#\.git$##' | grep -E '^[^/]+/[^/]+$' || true
}

mkdir -p "$wiki"/.claude "$wiki"/state \
  "$wiki"/raw/{notes,github,metrics,meetings,docs} \
  "$wiki"/pages/{business,work/incidents,work/vendors,team,value,decisions} \
  "$wiki"/pages/reports/{daily,weekly,monthly,lint}

copy CLAUDE.md CLAUDE.md
copy settings.json .claude/settings.json
copy sources.conf sources.conf
if [ ! -e "$wiki/config.sh" ]; then
  sed "s#^GH_REPOS=.*#GH_REPOS=\"$(detect_repo)\"#" "$root/templates/config.sh" > "$wiki/config.sh"
fi

page index.md "Index" index
page log.md "Log" log
page overview.md "Overview" overview
page business/business.md "Business" business
page business/future.md "Future and targets" business
page business/glossary.md "Glossary" business
page business/faq.md "FAQ" business
page work/scope.md "Scope" work
page work/issues.md "Issues" issue
page work/risks.md "Risks" risk
page work/open-questions.md "Open questions" work
page team/roles.md "Roles" team
page team/performance.md "Team performance" team
page team/experiments.md "Improvement experiments" team
page team/self.md "Self-improvement" team
page value/delivered.md "Value delivered" value
page value/suggestions.md "Suggestions" value

if git -C "$project" rev-parse --git-dir >/dev/null 2>&1; then
  exclude="$(git -C "$project" rev-parse --git-path info/exclude)"
  case "$exclude" in /*) ;; *) exclude="$project/$exclude" ;; esac
  mkdir -p "$(dirname "$exclude")"
  grep -qx '/wiki/' "$exclude" 2>/dev/null || echo '/wiki/' >> "$exclude"
  echo "git: /wiki/ is listed in .git/info/exclude (never committed)"
else
  echo "git: not a git repo, nothing to exclude"
fi

case "$project" in
  "$HOME/Desktop"*|"$HOME/Documents"*|"$HOME/Downloads"*|"$HOME/Library/Mobile Documents"*)
    echo "NOTE: this project is in a folder macOS protects. The 03:00 job needs access to it:"
    echo "      System Settings → Privacy & Security → Full Disk Access → add /bin/bash"
    echo "      (or Files and Folders). Without it the nightly run stalls or fails." ;;
esac

mkdir -p "$home_cfg/bin"
touch "$home_cfg/projects"
grep -qxF "$project" "$home_cfg/projects" || echo "$project" >> "$home_cfg/projects"
command cp -f "$root/scripts/nightly.sh" "$root/scripts/collect.sh" "$root/scripts/sources.sh" "$root/scripts/dashboard.mjs" "$home_cfg/bin/"
bash "$root/scripts/install-schedule.sh"

. "$wiki/config.sh"
echo "wiki: created $wiki"
echo "repos: ${GH_REPOS:-<empty: set GH_REPOS in wiki/config.sh>}"
echo "registered: $(wc -l < "$home_cfg/projects" | tr -d ' ') project(s) in $home_cfg/projects"
