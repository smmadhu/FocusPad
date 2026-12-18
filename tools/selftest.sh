#!/bin/zsh
# Runs the in-app self-test against a fresh isolated store in /tmp.
# Exit code 0 when every check passed.
set -u
store=/tmp/FocusPad-self-store
rm -rf "$store"
~/Applications/FocusPad.app/Contents/MacOS/FocusPad --selftest --support-dir "$store"
