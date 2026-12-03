#!/bin/bash
# Installs the launchd job that runs nightly.sh every day at 03:00 Mac local time,
# so the run follows the Mac's own time zone. Does nothing if the job is already loaded.
# launchd runs a missed job when the Mac wakes from sleep, but not if it was off.
set -eu

label=local.field-notes
plist="$HOME/Library/LaunchAgents/$label.plist"

if launchctl print "gui/$(id -u)/$label" >/dev/null 2>&1; then
  echo "schedule: already installed ($label, 03:00 daily)"
  exit 0
fi

mkdir -p "$HOME/Library/LaunchAgents" "$HOME/Library/Logs"
cat > "$plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>Label</key><string>$label</string>
  <key>ProgramArguments</key>
  <array><string>/bin/bash</string><string>$HOME/.config/field-notes/bin/nightly.sh</string></array>
  <key>StartCalendarInterval</key>
  <dict><key>Hour</key><integer>3</integer><key>Minute</key><integer>0</integer></dict>
  <key>EnvironmentVariables</key>
  <dict><key>PATH</key><string>/usr/local/bin:/opt/homebrew/bin:$HOME/.local/bin:/usr/bin:/bin:/usr/sbin:/sbin</string></dict>
  <key>StandardOutPath</key><string>$HOME/Library/Logs/field-notes.log</string>
  <key>StandardErrorPath</key><string>$HOME/Library/Logs/field-notes.log</string>
</dict>
</plist>
EOF
launchctl bootstrap "gui/$(id -u)" "$plist"
echo "schedule: installed $label (03:00 daily, log ~/Library/Logs/field-notes.log)"
