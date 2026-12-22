# App Store Connect: App Privacy answers

What to set under App Store Connect → Meshurement → App Privacy, and why.
Mirrors `NSPrivacyCollectedDataTypes` in `ios/Runner/PrivacyInfo.xcprivacy`
(keep the two in step). Rewritten 2026-12-11 for 1.2.0, which has no AI.

**Change the answers when 1.2.0 goes live, not before:** they cover every
version people can download, and 1.1.1 still has the AI helpers.

## "Do you or your third-party partners collect data from this app?"

**Yes**, for one thing only. Everything the app records (sessions, positions,
radio data, backups) stays on the phone. What leaves it:

| Flow | Goes to | When | Kept |
|------|---------|------|------|
| Terrain elevation | Open Topo Data | when ground height lookups are on (Settings → Privacy; off by default) | third party; we have no control |
| Map tiles | our CloudFront (no logs), or OpenStreetMap | when map tiles are on | OpenStreetMap: its web server logs (tile area, IP) |

## Data types to declare

**Location → Precise Location.** Linked to the user's identity: No. Used for
tracking: No. Purpose: App Functionality. It is the measurement-point
coordinates (and so the base location) sent to Open Topo Data when ground
height lookups are on.

## Remove (they were for the AI helpers of 1.0 to 1.1.1)

- Identifiers → Device ID
- User Content → Other User Content
- Usage Data → Other Usage Data

Do not declare: Purchases (the app has none),
Contact Info, Financial Info, Diagnostics (no crash or analytics SDK).

## Privacy policy (hosted page, beta-site agent)

Drop the AI helpers paragraph once 1.2.0 is live, keeping one line for
people still on an older version until the AI server is gone (30 days after
1.2.0), and that the app has no purchases.
