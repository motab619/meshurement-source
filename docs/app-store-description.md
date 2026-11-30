# Meshurement - App Store listing (DRAFT for review)

## App name (max 30)
Meshurement: LoRa Range Test  (28; set in App Store Connect 2026-11-13. The home-screen name stays "Meshurement", CFBundleDisplayName)

## Subtitle (max 30)
Compare Mesh Radio Performance  (30; set in App Store Connect 2026-11-13)

## Promotional text (max 170)
Walk or drive with two LoRa mesh nodes and see exactly where your link holds and where it drops, live on a map. Private channel, on-device, no account.  (151)

## Description (max 4000; 3988 chars, counted 2026-11-25: full Meshtastic attribution and no faster pings (Meshtastic LLC 2026-11-25); relays, base logger and Network Mode added 2026-11-22; not yet set in App Store Connect)
Meshurement turns two LoRa mesh nodes into a coverage-mapping kit. Leave one node at home (the base) and carry the other, paired to your iPhone, on a walk or a drive. The app records how well you hear the base and whether the base hears you, tagged with your GPS position, and shows it live on a map.

It measures instead of predicting: how far does your setup really reach, here, with your antenna and settings?

WORKS WITH
Meshtastic®-compatible Bluetooth nodes running firmware 2.5 or later. MeshCore companion nodes work too. A range test needs two nodes: a fixed base and one you carry.

LIVE WHILE YOU MOVE
- Map dots for every packet heard, coloured green to red by link margin
- Live SNR and RSSI charts
- Ping results shown as delivered, relayed or failed
- Field Report: a shareable card of each session

MEASURES BOTH DIRECTIONS
The base sends a beacon on a schedule you choose, so you see how well you hear it. Your phone pings the base (once a minute on LongFast), so you see whether it hears you.

WORKS IN YOUR POCKET
- Keeps recording with the phone locked
- Alerts when you go out of range, come back, or the Bluetooth link to your node drops

PRIVATE-CHANNEL TESTING
Node Setup backs up your nodes, then puts them on a private, encrypted test channel. A range test adds no traffic to the public mesh and will not start on a public channel.

RELAYS AND A BASE LOGGER
- Add relay nodes to your test channel and see where a relay carries the link
- A second phone at the base answers each ping with how well the base heard you

NETWORK MODE
Drive with one node and map how many nodes of the mesh around you it hears. It listens on the mesh's own channel; on Meshtastic® it may send a trace route when the channel is quiet, 6 an hour at most (can be turned off).

TOPO MAP, FREE
Terrain adds hill shading and 100 ft contours to show the ridge that blocks your link. US only (parts of Alaska).

COMPARE AND EXPORT
- Compare presets, antennas and nodes on one route (Pro)
- Export any session as CSV for GIS or a spreadsheet

YOUR DATA STAYS YOURS
No account, no ads, no analytics, no tracking. Map tiles come from our tile server or OpenStreetMap, which see the area you view (tiles can be turned off). The optional terrain view sends measurement-point coordinates to Open Topo Data. The optional AI analysis (Pro) sends a numbers-only summary, never positions, to our server and on to Anthropic, only when you ask. Nothing else leaves the phone unless you export it.

GOOD TO KNOW
- A node takes one Bluetooth app at a time; close other radio apps first.
- Map tiles need a data connection. Map data © OpenStreetMap contributors.

MESHUREMENT PRO
Optional subscription that adds guided tests (planned comparisons of antennas, nodes or settings), side-by-side comparison of sessions with AI analysis, more than two hardware profiles, the Live Activity (iPhone), changing the base from a distance (Meshtastic®), extra Field Report styles, more than one relay, base log import and the Network Mode density view. Everything else above is free. $6.99 a year with a 1-month free trial. Payment is charged to your Apple Account when you confirm. The subscription renews automatically unless you turn it off at least 24 hours before the end of the current period. Manage or cancel it in your App Store account. If Pro lapses, everything you made stays viewable and exportable.
Terms of Use: https://www.apple.com/legal/internet-services/itunes/dev/stdeula/
Privacy Policy: https://meshurement.com/privacy

OPEN SOURCE
Free software under the GPL-3.0. Source code: https://github.com/motab619/meshurement-source

Meshtastic® is a registered trademark of Meshtastic LLC. Meshtastic software components are released under various licenses, see GitHub for details. No warranty is provided - use at your own risk. This app is not affiliated with or endorsed by Meshtastic LLC. MeshCore™ is a trademark of MeshCore Technologies Limited; this app is not affiliated with or endorsed by it.

## Keywords (max 100, comma-separated)
<!-- Deliberately excludes "meshtastic": it is a registered trademark of Meshtastic LLC, which we do not own. Apple rejects trademarked keywords the developer has no rights to. Describe compatibility in the description instead. -->
node,coverage,signal,snr,rssi,gps,map,antenna,off-grid,walk test,link,repeater,preset,hiking,ham,ble  (100; drops the words already in the name and subtitle: lora, range, test, mesh, radio, compare, performance. Apple counts each word once across name, subtitle and keywords. No other apps' names or brands: meshtastic, meshcore, heltec, t1000)

## Support URL
https://meshurement.com/support

## Privacy Policy URL
https://meshurement.com/privacy

## Marketing URL (optional)
https://plateaunerd.com

## What to test (TestFlight, external testers)
You need two LoRa mesh nodes (Bluetooth devices, e.g. Seeed T1000-E). Close the official radio app, connect, run Settings > Node Setup on both nodes, leave the base somewhere fixed, start a session and walk. Please report: pairing problems, where the map says out of range but you could still hear the base, and anything confusing in Node Setup. Node Setup replaces channels on both nodes (a backup is saved first).
