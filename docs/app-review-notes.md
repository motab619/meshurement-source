# Meshurement - App Review notes (paste into App Store Connect > App Review Information > Notes)

Submit builds made by `cd ios && fastlane release`. Since 2026-11-18 no iOS build unlocks Pro (both lanes refuse unlock defines), so the reviewer always sees the real paywall outside the demo.

## Notes (text for App Store Connect; 3936 of 4000 characters, saved on the 1.0 version 2026-11-24)

Apple's Notes field holds 4000 characters. This is the text that is in App Store Connect; change both together. The longer first draft (6342 characters, with the full feature tour) is in git history before 2026-11-24.

Thank you for reviewing Meshurement.

WHAT THE APP NEEDS
Meshurement measures the radio link between two LoRa mesh nodes: a fixed "base" node and a "mobile" node paired to the iPhone or iPad over Bluetooth (Meshtastic®-compatible or MeshCore companion nodes). Without nodes the Live map stays empty, so the app has a sample-data demo, and a screen recording with real nodes is attached.

DEMO WITHOUT NODES
1. Settings (bottom tab) > About Meshurement (at the bottom).
2. Long-press the Meshurement wordmark at the top.
3. Tap "Open demo", close the app (swipe it away) and open it again.
The app now runs on sample data (a pretend connected node and recorded sessions at La Quinta Cove, California): map, charts, pings, coverage maps, Compare, Field Reports and the guided-test planner. Nothing is sent over Bluetooth and no permission prompts appear. Every Pro feature is on in the demo, so the paywall and PRO tags do not appear there: please check the subscription first. To leave: long-press the wordmark again, tap "Leave demo", reopen the app.

SUBSCRIPTION (MESHUREMENT PRO)
Auto-renewable yearly subscription, $6.99/year, 1-month free trial. The core app is free. Outside the demo, the paywall opens without nodes from:
- Settings > About Meshurement > "Meshurement Pro", or
- Coverage tab > "Plan a test" (marked PRO) > pick a test > Next.
It shows the price, trial, renewal terms, Restore Purchases, Terms of Use and Privacy Policy. Pro adds: guided tests, comparing sessions (with optional AI analysis), more than two hardware profiles, the Live Activity (iPhone only), changing the base node from a distance (Meshtastic nodes), three extra Field Report styles, more than one relay node, base log import, and Network Mode's density view and node filter. If Pro lapses, everything already made stays viewable and exportable.

WHERE THE PRO FEATURES ARE (IN THE DEMO)
- Compare: Coverage tab > "La Quinta Cove – Medium Fast" > Compare (top right) > pick sessions A and B > Compare. "Analyze with AI" (turn on Settings > Privacy > "AI helpers" first) shows a sample labelled "Sample analysis (demo)" and sends nothing: our server only answers a genuine copy of the app with a real Pro purchase. A real analysis is in the recording.
- Guided tests: Coverage tab > "Plan a test". Planning works in the demo; running the steps needs two real nodes.
- Field Report styles: open a map > the report icon beside a session > pick a style (Pop, Bridge and Mission are Pro).
- Live Activity, relay nodes, the base logger, Network Mode and changing the base from a distance need real nodes; they are in the recording.

The lifetime product (com.andybrunker.meshAnalyzer.pro.lifetime) is not sold in the app. It exists only so beta testers can redeem App Store offer codes for it.

BACKGROUND LOCATION
While a session records, the app keeps receiving location with the phone locked, to tag each radio reading with its position and to alert when the base goes out of range. It stops when the session ends.

DATA
No account, ads, analytics or tracking. Map tiles come from our tile server or OpenStreetMap. Optional terrain lookups go to Open Topo Data and optional AI analysis to our server and Anthropic; both are off until turned on in Settings > Privacy. With AI on and Pro bought, each AI request also carries an App Attest assertion and the App Store's signed Pro transaction; these go to our server only and are not passed to Anthropic or stored. Range tests send nothing on public mesh channels and refuse to start on one. Network Mode is the one exception: it records what one node hears on the mesh's own channel and, on Meshtastic nodes, may send a standard trace route when the channel is quiet (at most 6 an hour, 5 minutes apart; a switch on the start sheet turns it off). Nothing is uploaded to a server.

Contact: https://meshurement.com/support

## Still to do before submission

- Attach a screen recording with two real nodes: connect, Node Setup, a session with the phone locked, the out-of-range alert, the Live Activity, the paywall purchase and Restore (sandbox), a MeshCore connection, an AI analysis and a guided test.
- Fill in the IAP review notes for the lifetime product (offer codes only) with a StoreKit-test screenshot of the "Lifetime plan" card.
