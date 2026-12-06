# Framed store screenshots

Six screenshots per device with a headline over the app screen, on the
brand's navy: `ios/fastlane/store-shots/en-US/` (iPhone 1320 x 2868,
iPad 2064 x 2752). They are separate from `ios/fastlane/screenshots/`
(the plain set `fastlane snapshot` writes), so neither overwrites the other.

Made 2026-12-05 for the version after 1.1. Not uploaded anywhere yet.

## Rebuild

```bash
flutter build ios --simulator --debug
tool/store_shots/capture.sh <iPhone 18 Pro Max udid> /tmp/shots/iphone
tool/store_shots/capture.sh <iPad Pro 13-inch udid>  /tmp/shots/ipad
mkdir -p /tmp/shots/cards
STORE_SHOTS_CARD_DIR=/tmp/shots/cards flutter test test/store_shots/demo_cards_test.dart
/Applications/Xcode.app/Contents/Developer/usr/bin/python3 \
  tool/store_shots/make_store_shots.py /tmp/shots /tmp/shots/cards ios/fastlane/store-shots/en-US
```

Don't run the simulator build and `flutter test` at the same time: they
fight over `ios/Flutter/ephemeral`. Run a device build only after
`flutter clean` (see CLAUDE.md, simulator builds).

## What is in them

Headlines, labels and the order are the `SHOTS` list in
`make_store_shots.py`; the last image is text only (`PANEL_ROWS`) and
carries the full trademark statement, because it names Meshtastic and
MeshCore. Screens are the demo (La Quinta Cove), dark appearance; the
comparison cards are the demo's two antenna drives in the Night, Pop and
Mission styles. The Survey shot is the demo's two-node drive
(`-demoScreen network-both`: round marks Meshtastic, diamonds MeshCore).

## Enlargements and the map key

`ZOOMS` in `make_store_shots.py` lays an enlargement of part of a capture
over the device: a round magnifier on the two-mesh Survey map (the marks
are small) and, on iPad, the line-of-sight sheet shown larger. The boxes
are fractions of the capture, so check them after a retake that moves the
map. Shots in `MESH_KEY` get the map's key under the headline (round =
Meshtastic, diamond = MeshCore).
