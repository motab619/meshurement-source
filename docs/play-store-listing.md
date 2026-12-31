# Meshurement - Google Play listing (Android)

Rewritten 2026-12-15 for Android 1.2.0 from the iOS 1.2.0 description in
`docs/app-store-description.md` (free, no AI, no in-app purchases): headed
sections with bullets (closed-test feedback), the title's spare characters
used as on iOS, and Meshtastic LLC's full trademark statement word for word.
Differences from iOS: no Live Activity, no second-phone base logger line
(check on Android before adding it), a Samsung battery line, "phone" for
"iPhone". Set in Play Console 2026-12-24 (saved in Publishing overview, not yet sent for review). Keep the two
in step.

Rules: never "Meshtastic" in the title or short description; wherever the
description names Meshtastic, the full statement below stays word for word.
No HTML tags: Play Console's own preview shows them as text. The bullets are plain "•".

## App name (max 30)
Meshurement: LoRa Range Test  (28; as on iOS. the closed test had "Meshurement")

## Short description (max 80)
Walk or drive with your LoRa mesh nodes and map where the signal holds or drops  (79)

## Full description (max 4000; 3199 chars)
Meshurement measures LoRa mesh coverage where you actually are. Carry a node paired to your phone on a walk or a drive, and the app records what it hears, tagged with your GPS position, live on a map.

It measures instead of predicting: how far does your setup really reach, here, with your antenna and settings?

WORKS WITH
• Meshtastic®-compatible Bluetooth nodes, firmware 2.5 or later
• MeshCore companion nodes

SURVEY: MAP THE MESH AROUND YOU
• Drive with one node and log every node you hear, direct or through a relay
• Add a second node and record two meshes on one drive, on one map
• A written summary after each drive, and every Survey together on one map
• Tap a node to see where you heard it
• Listens on the mesh's own channel. When it goes quiet, it may ask nodes in direct range to answer: one packet, not relayed, a few times an hour at most (can be turned off)

LINK TEST: TEST YOUR OWN LINK
• Leave one node at home (the base) and carry the other
• The base sends a beacon, so you see how well you hear it
• Your phone pings the base every 30 seconds, so you see whether it hears you
• A signal meter that moves with each reply, and map dots coloured green to red by link margin
• Add relay nodes and see where a relay carries the link

PRIVATE TEST CHANNEL
• Node Setup backs up your nodes, then puts them on a private, encrypted test channel
• A Link test adds no traffic to the public mesh and will not start on a public channel

WORKS IN YOUR POCKET
• Keeps recording with the phone locked
• Alerts when you go out of range, come back, or the Bluetooth link to your node drops

TOPO MAP
• Hill shading and 100 ft contours show the ridge that blocks your link (US only)

SHARE AND EXPORT
• Field Report: a shareable card of a session or a Survey, with no map coordinates
• Export any session as CSV

YOUR DATA STAYS YOURS
• No account, no ads, no analytics, no tracking
• Map tiles come from our tile server or OpenStreetMap, which see the area you view (tiles can be turned off)
• The optional terrain view sends measurement-point coordinates to Open Topo Data
• Nothing else leaves the phone unless you export it

FREE, EVERY FEATURE
No subscription, no in-app purchases, nothing locked: guided tests, side-by-side comparison, hardware profiles, relays and every Field Report style are included.

GOOD TO KNOW
• A node takes one Bluetooth app at a time: close other radio apps first
• Map tiles need a data connection. Map data © OpenStreetMap contributors
• Needs Nearby devices (Bluetooth), location and notification permission
• Samsung phones: set Meshurement's battery use to Unrestricted for long sessions

OPEN SOURCE
Free software, GPL-3.0. Source code: https://github.com/motab619/meshurement-source
Privacy Policy: https://meshurement.com/privacy

Meshurement™ is a trademark of Andy Brunker.

Meshtastic® is a registered trademark of Meshtastic LLC. Meshtastic software components are released under various licenses, see GitHub for details. No warranty is provided - use at your own risk. This app is not affiliated with or endorsed by Meshtastic LLC. MeshCore™ is a trademark of MeshCore Technologies Limited; this app is not affiliated with or endorsed by it.

## Graphics (in ~/Desktop/Meshurement-Play)
- App icon 512x512: `icon-512.png` (from the iOS 1024 icon)
- Feature graphic 1024x500: `feature-graphic-1024x500.png` (logo + wordmark from `assets/brand/splash.png`)
- Phone screenshots 1080x2110: `screenshots-1.2.0/1-live.png` to `6-field-report.png` (1.2.0 demo mode on the Galaxy A16, 2026-12-21, status and navigation bars cropped; demo screens map, network-both, compare, terrain, estimated, report; each needs about 45 s to build on that phone). The set in `screenshots/` is the 0.9 design: don't use it. The `terrain` demo leaves the phone's own map style on Terrain; set it back.

## Contact details (Store settings)
Email support@meshurement.com, website https://meshurement.com, no phone. Category: Tools.
