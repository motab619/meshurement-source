#!/bin/bash
# Meshurement - maps LoRa mesh radio coverage.
# Copyright (C) 2026 Andy Brunker (Plateau Nerd)
# SPDX-License-Identifier: GPL-3.0-or-later
# Free software under the GNU GPL v3 or later, WITHOUT ANY WARRANTY; see LICENSE.
#
# The demo screens the framed store screenshots use, from one simulator in
# dark appearance:  capture.sh <simulator udid> <out dir>
# Build first: flutter build ios --simulator --debug
set -u
U=$1; O=$2; B=com.andybrunker.meshAnalyzer; mkdir -p "$O"
xcrun simctl boot "$U" 2>/dev/null; xcrun simctl bootstatus "$U" >/dev/null 2>&1
xcrun simctl ui "$U" appearance dark
xcrun simctl status_bar "$U" override --time "9:41" --batteryState charged \
  --batteryLevel 100 --cellularBars 4 --wifiBars 3
xcrun simctl install "$U" build/ios/iphonesimulator/Runner.app

# The map style is a remembered setting in the app's own preferences.
style() {
  xcrun simctl terminate "$U" $B >/dev/null 2>&1; sleep 2
  local c; c=$(xcrun simctl get_app_container "$U" $B data)
  xcrun simctl spawn "$U" defaults write "$c/Library/Preferences/$B" \
    flutter.map_style -string "$1"
}
# shot <demo screen> <file name> <seconds to wait for data and tiles>
shot() {
  xcrun simctl terminate "$U" $B >/dev/null 2>&1; sleep 1
  SIMCTL_CHILD_MESH_DEMO=$1 xcrun simctl launch "$U" $B -MeshDemo -demoScreen "$1" >/dev/null
  sleep "$3"; xcrun simctl io "$U" screenshot "$O/$2.png" >/dev/null 2>&1; echo "$2"
}

shot session warmup 15   # a first launch can open on the welcome pages
rm -f "$O/warmup.png"
# Live dims its map in the dark; Streets stays clean there, Terrain goes grey.
# Twice: the first launch fetches the map tiles, the second is taken while
# the meter's last reading is still fresh.
style standard; shot map live-streets 40; shot map live-streets 9
style terrain
shot network-both survey-both 75   # a two-node drive: both meshes
shot estimated estimated 50
shot profile profile 45
xcrun simctl terminate "$U" $B
xcrun simctl ui "$U" appearance light; xcrun simctl status_bar "$U" clear
