# Meshurement - App Store listing (DRAFT for review)

## App name (max 30)
Meshurement: LoRa Range Test  (28; set in App Store Connect 2026-11-13. The home-screen name stays "Meshurement", CFBundleDisplayName)

## Subtitle (max 30)
Compare Mesh Radio Performance  (30; set in App Store Connect 2026-11-13)

## Promotional text (max 170)
Walk or drive with two LoRa mesh nodes and see exactly where your link holds and where it drops, live on a map. Private channel, on-device, no account.  (151)

## Description (max 4000; 3994 chars, 1.1 draft 2026-12-01: Survey / Link test names, second node, ask nearby nodes, 30 s pings, Survey AI sends node names; not yet set in App Store Connect)
Meshurement measures LoRa mesh coverage where you actually are. Carry a node paired to your iPhone on a walk or a drive, and the app records what it hears, tagged with your GPS position, live on a map.

It measures instead of predicting: how far does your setup really reach, here, with your antenna and settings?

WORKS WITH
Meshtastic®-compatible Bluetooth nodes running firmware 2.5 or later, and MeshCore companion nodes.

TWO WAYS TO TEST

SURVEY: MAP THE MESH AROUND YOU
- Drive with one node and log every node you hear, direct or through a relay
- Add a second node and record two meshes on one drive, on one map
- A written summary after each drive, and All drives: every Survey on one map
- Tap a node to see where you heard it
- It listens on the mesh's own channel. When the channel goes quiet it may ask the nodes in direct range to answer: a single packet that is not relayed, a few times an hour at most (can be turned off)

LINK TEST: TEST YOUR OWN LINK
- Leave one node at home (the base) and carry the other
- The base sends a beacon, so you see how well you hear it. Your phone pings the base every 30 seconds, so you see whether it hears you
- A signal meter that moves with each reply, map dots coloured green to red by link margin
- Add relay nodes and see where a relay carries the link
- A second phone at the base can answer each ping with how well the base heard you

PRIVATE-CHANNEL LINK TESTS
Node Setup backs up your nodes, then puts them on a private, encrypted test channel. A Link test adds no traffic to the public mesh and will not start on a public channel.

WORKS IN YOUR POCKET
- Keeps recording with the phone locked
- Alerts when you go out of range, come back, or the Bluetooth link to your node drops

TOPO MAP, FREE
Terrain adds hill shading and 100 ft contours to show the ridge that blocks your link. US only (parts of Alaska).

SHARE AND EXPORT
- Field Report: a shareable card of a session or a Survey, with no map coordinates
- Export any session as CSV for GIS or a spreadsheet

YOUR DATA STAYS YOURS
No account, no ads, no analytics, no tracking. Map tiles come from our tile server or OpenStreetMap, which see the area you view (tiles can be turned off). The optional terrain view sends measurement-point coordinates to Open Topo Data. The optional AI analysis (Pro) sends a summary in numbers, plus node names for a Survey, never positions, to our server and on to Anthropic, only when you ask. Nothing else leaves the phone unless you export it.

GOOD TO KNOW
- A node takes one Bluetooth app at a time; close other radio apps first.
- Map tiles need a data connection. Map data © OpenStreetMap contributors.

MESHUREMENT PRO
Optional subscription that adds guided tests (planned comparisons of antennas, nodes or settings), side-by-side comparison of sessions, AI analysis, more than two hardware profiles, the Live Activity (iPhone), changing the base from a distance (Meshtastic®), extra Field Report styles, more than one relay, base log import and the Survey density view. Everything else above is free. $5.00 a year with a 1-month free trial. Payment is charged to your Apple Account when you confirm. The subscription renews automatically unless you turn it off at least 24 hours before the end of the current period. Manage or cancel it in your App Store account. If Pro lapses, everything you made stays viewable and exportable.
Terms of Use: https://www.apple.com/legal/internet-services/itunes/dev/stdeula/
Privacy Policy: https://meshurement.com/privacy

OPEN SOURCE
Free software under the GPL-3.0. Source code: https://github.com/motab619/meshurement-source

Meshurement™ is a trademark of Andy Brunker.

Meshtastic® is a registered trademark of Meshtastic LLC. Meshtastic software components are released under various licenses, see GitHub for details. No warranty is provided - use at your own risk. This app is not affiliated with or endorsed by Meshtastic LLC. MeshCore™ is a trademark of MeshCore Technologies Limited; this app is not affiliated with or endorsed by it.

## What's New in 1.1.1 (max 4000; draft 2026-12-05, not yet set)
- Line of sight: a new key on the Link test map. Tap it, then a spot, to see the hills between that spot and your base.
- Survey with a MeshCore node: packets passed on by a repeater you also heard directly are now credited to that repeater, instead of an unnamed relay.
- A Survey recorded with two nodes is counted as one drive in the map's summary.
- A Meshtastic node with a wrong clock no longer makes every packet look like a repeat.
- The demo's antenna comparison now uses a node whose antenna can be changed.

## What's New in 1.1 (max 4000; draft 2026-12-01, not yet set)
A new front panel, and a second way to use the app.

SURVEY
- Drive with one node and map every node you hear on the mesh around you. No base node needed.
- Add a second node and record two meshes on the same drive, on one map.
- A written summary after each drive: how many nodes, how you heard them, and what to try next.
- All drives: every Survey on one map. Tap a node to see where you heard it.
- When the channel goes quiet, the app can ask the nodes in direct range to answer (a few times an hour at most; can be turned off).

LINK TEST
- The range test with a base and a mobile node, now started from one panel that says what is ready.
- A signal meter that moves with each reply, and a countdown to the next ping.
- Ending a test opens its results.

LIVE SCREEN
- One screen for both modes, with one place for alerts: Bluetooth link lost, GPS lost, base not heard.
- Details sheet with charts, airtime and nodes.
- Redesigned Live Activity for the lock screen and Dynamic Island (Pro).

ALSO NEW
- Colour-blind safe signal colours (Settings, Display).
- Showing one node on a Survey map is free.
- AI reading of a Survey (Pro).
- Pings are sent every 30 seconds by default and never faster than the recommended rate.
- Meshurement Pro is now $5.00 a year.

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
