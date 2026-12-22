# Meshurement - App Review notes (paste into App Store Connect > App Review Information > Notes)

Submit builds made by `cd ios && fastlane release`.

## Notes (text for App Store Connect; 2701 of 4000 characters, draft for 1.2.0, not yet set)

Apple's Notes field holds 4000 characters. The text set for 1.1 is in git history before 2026-12-11. The longer first draft (6342 characters, with the full feature tour) is in git history before 2026-11-24.

WHAT THE APP NEEDS
Meshurement measures LoRa mesh radio coverage with a node paired to the iPhone or iPad over Bluetooth (Meshtastic®-compatible or MeshCore companion nodes). A Link test uses two nodes, a fixed "base" and a "mobile"; a Survey uses one and maps the nodes it hears. Without nodes the Live map stays empty, so the app has a demo, and a recording with real nodes is attached.

DEMO WITHOUT NODES
1. Settings > About Meshurement.
2. Long-press the Meshurement wordmark at the top.
3. Tap "Open demo", close the app (swipe it away) and open it again.
The app now runs on sample data (a pretend connected node and recorded sessions at La Quinta Cove): map, charts, pings, coverage maps, Compare, Field Reports and the guided-test planner. Nothing is sent over Bluetooth and no permission prompts appear. To leave: long-press the wordmark again, tap "Leave demo", reopen the app.

FREE APP, NO IN-APP PURCHASES
Since 1.2.0 every feature is free. There is no subscription, paywall, in-app purchase or account. Earlier versions sold "Meshurement Pro"; those products are off sale. Someone whose old yearly subscription was still running sees one message that the app is free now, with a link to Apple's subscriptions page.

WHERE THINGS ARE (IN THE DEMO)
- Compare: Results tab > "La Quinta Cove – Medium Fast" > Compare (top right) > pick sessions A and B > Compare.
- Guided tests: Results tab > "Plan a test". Planning works in the demo; running the steps needs two real nodes.
- Field Report: open a map > the report icon beside a session > pick a style.
- Live Activity, a Survey and changing the base from a distance need real nodes; they are in the recording (made with an earlier version, so it also shows an AI reading that has since been removed). Relay nodes and the base logger need a third node and are not shown.

BACKGROUND LOCATION
While a session records, the app keeps receiving location with the phone locked, to tag each radio reading with its position and to alert when the base goes out of range. It stops when the session ends.

DATA
No account, ads, analytics or tracking. Map tiles come from our tile server or OpenStreetMap. Optional terrain lookups go to Open Topo Data and are off until turned on in Settings > Privacy. Link tests send nothing on public mesh channels and refuse to start on one. A Survey is the one exception: it records what a node hears on the mesh's own channel and, when the channel is quiet, may ask the nodes in direct range to answer with one packet that is not relayed (Meshtastic nodes: at most 6 an hour, 5 minutes apart; a switch on the start panel turns it off). Nothing is uploaded to a server.

Contact: https://meshurement.com/support
