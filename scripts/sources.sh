#!/bin/bash
# Pulls the extra sources listed in wiki/sources.conf into raw/, without any AI call.
# Usage: sources.sh <wiki dir>
# Line formats in sources.conf (blank lines and lines starting with # are skipped):
#   dir <name> <path>      (relative paths start at the folder holding wiki/)
#                          copies text files changed since the last run into raw/local/<name>/,
#                          keeping their relative paths (a mirror: newer copies replace older)
#   cmd <name> <command>   runs the command from the wiki's parent folder and saves its
#                          output to raw/cmd/<name>/<today>.md
#   mcp <name> <request>   handled by the nightly AI run (see nightly.sh), skipped here
# Only text-like files up to 200 KB are copied, so binaries and dumps stay out of raw/.
set -u

wiki=$1
conf="$wiki/sources.conf"
[ -f "$conf" ] || exit 0
today=$(date +%F)

# Copies changed text files from one local folder into raw/local/<name>/.
# Each folder has its own marker (state/source-<name>), so a newly added folder
# gets a full first copy even when the others were pulled before.
pull_dir() {
  local name=$1 src=${2/#\~/$HOME} dest="$wiki/raw/local/$1" n=0 newer=()
  local marker="$wiki/state/source-$1" started
  started=$(date +%s)
  case "$src" in /*) ;; *) src="$wiki/../$src" ;; esac
  [ -d "$src" ] || { echo "sources: dir $name: $src not found"; return; }
  [ -e "$marker" ] && newer=(-newer "$marker")
  while IFS= read -r f; do
    mkdir -p "$dest/$(dirname "$f")"
    cp "$src/$f" "$dest/$f" && n=$((n + 1))
  done < <(cd "$src" && find . -type f "${newer[@]}" -size -200k \
    \( -name '*.md' -o -name '*.txt' -o -name '*.json' -o -name '*.yaml' -o -name '*.yml' \
       -o -name '*.csv' -o -name '*.html' -o -name '*.rst' -o -name '*.adoc' \) \
    -not -path '*/.git/*' -not -path '*/node_modules/*' | sed 's#^\./##')
  mkdir -p "$wiki/state"
  touch -t "$(date -r "$started" +%Y%m%d%H%M.%S)" "$marker"
  echo "sources: dir $name: $n file(s)"
}

# Runs one command and saves its output as today's file for that source.
pull_cmd() {
  local name=$1 cmd=$2 out="$wiki/raw/cmd/$1/$today.md"
  mkdir -p "$(dirname "$out")"
  if (cd "$wiki/.." && bash -c "$cmd") > "$out.tmp" 2>&1 < /dev/null; then
    mv "$out.tmp" "$out"
    echo "sources: cmd $name: $(wc -c < "$out" | tr -d ' ') bytes"
  else
    mv "$out.tmp" "$out.failed"
    echo "sources: cmd $name failed (see raw/cmd/$name/$today.md.failed)"
  fi
}

while read -r kind name rest; do
  case "$kind" in
    ''|\#*) ;;
    dir) pull_dir "$name" "$rest" ;;
    cmd) pull_cmd "$name" "$rest" ;;
    mcp) ;;
    *) echo "sources: unknown type '$kind' in sources.conf" ;;
  esac
done < "$conf"
