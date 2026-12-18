#!/bin/zsh
# Snapshots of every panel state and drawer in light and dark, with sample data,
# on a fresh isolated store. Writes /tmp/FocusPad-shots/<state>-<light|dark>.png
# plus a matching -layout.json for each.
# Usage: tools/snap.sh
#        APP_SNAPSHOT_STATES=panel-timer,sessions tools/snap.sh
set -u
app=~/Applications/FocusPad.app/Contents/MacOS/FocusPad
store=/tmp/FocusPad-test-store
shots=/tmp/FocusPad-shots
rm -rf "$store" "$shots"
APP_SNAPSHOT=$shots "$app" --support-dir "$store" "$@"
