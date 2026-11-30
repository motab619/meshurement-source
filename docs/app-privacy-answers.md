# App Store Connect: App Privacy answers

What to set under App Store Connect → Meshurement → App Privacy, and why.
Mirrors `NSPrivacyCollectedDataTypes` in `ios/Runner/PrivacyInfo.xcprivacy`
(keep the two in step). Written 2026-11-04 from the audit
(`docs/audit/2026-11-04/compliance.md`, "App Privacy answers and the privacy
manifest do not cover the AI routes").

## "Do you or your third-party partners collect data from this app?"

**Yes.** Everything else the app records (sessions, positions, radio data,
backups) stays on the phone and is not "collected" in Apple's sense. The
off-device flows are:

| Flow | Goes to | When | Kept |
|------|---------|------|------|
| AI analysis (Analyze on a comparison or a guided-test result) | our Lambda, then Anthropic | only when the user taps Analyze with the AI switch on | Lambda: a random install id (legacy lane) or the App Attest key id (verified lane) in quota counters, up to about 34 days; the attested key's id, public key and counter until 90 days after its last use; nothing else stored. Anthropic: per its API data policy |
| AI request proof (verified lane, iOS with Pro, since 2026-11-20) | our Lambda only (never Anthropic) | with every AI request above | App Attest assertion: checked, not stored (the key record above is updated). StoreKit signed transaction (JWS): checked in real time, **not stored**, not logged |
| AI plan parsing (typed request on Plan a test → Ask) | our Lambda, then Anthropic | only when the AI switch is on and the user types a request and taps Next | as above |
| Terrain elevation | Open Topo Data | when terrain is on (Settings → Privacy) | third party; we have no control |
| Map tiles | OpenStreetMap or our CloudFront | when map tiles are on | standard web server logs (tile area, IP) |

## Data types to declare

For every type below: **Linked to the user's identity: No. Used for
tracking: No. Purpose: App Functionality** (only).

1. **Identifiers → Device ID**
   The random install id (`ai_device_id`, a UUID made by the app, not the
   IDFA or IDFV) sent as `X-Device-Id` and stored by the Lambda in DynamoDB
   counters (`dev#<id>#<day>` and `devm#<id>#<month>`, TTL up to about 34
   days) to enforce the daily and monthly limits. This is the part that
   clearly does not fit the optional-disclosure exception, because it is
   kept after the request.
   Since verified access (2026-11-20) iOS builds with Pro also send an App
   Attest key id (made by the Secure Enclave for this install, not the
   IDFV). The Lambda keeps it with its public key, sign counter and
   environment (`akey#<id>`, deleted 90 days after its last use) and counts
   quotas on it (`key#`/`keym#`, same TTLs as above). Same category, same
   answers (not linked, not tracking, App Functionality); only the
   retention in the policy wording changes.

2. **User Content → Other User Content**
   The sentence typed on the Ask screen (plan parser, up to 500 characters)
   and the optional question typed above Analyze (up to 300 characters),
   plus the names of saved antenna/radio profiles and range settings. Sent
   to Anthropic to produce the reply; not stored by our server.

3. **Usage Data → Other Usage Data**
   The numbers-only digest of a comparison or test result (packet counts,
   SNR/RSSI medians, ping success counts, airtime, distances from the base,
   app version). If you read this as measurement data rather than usage,
   "Other Data → Other Data Types" is the alternative; pick one and use the
   matching manifest key (`NSPrivacyCollectedDataTypeOtherUsageData` now,
   `NSPrivacyCollectedDataTypeOtherDataTypes` otherwise).

4. **Location → Precise Location**
   Measurement-point coordinates (and so the base location) sent to Open
   Topo Data when terrain elevation is on. Kept as recommended in the
   previous audit; drop it from both App Store Connect and the manifest
   only if you decide it qualifies for the real-time processing exception.

Do not declare: Contact Info, Health, Financial Info (StoreKit is Apple's),
Contacts, Browsing/Search History, Purchases (see below), Diagnostics (no
crash or analytics SDK), Sensitive Info.

**Purchases (decided 2026-11-20, owner to confirm).** Verified access sends
the App Store's signed transaction for the Pro purchase (product id, dates,
transaction ids, environment) to our Lambda with each AI request. Apple
counts data as "collected" when it leaves the device in a way that lets us
access it "for a period longer than what is necessary to service the
transmitted request in real time". The Lambda verifies the JWS while it
answers that request and keeps nothing from it (no storage, no logging of
its contents; `tests/test_verified.py` checks neither the JWS nor the
original transaction id reaches the table or the logs), so it falls under
the real-time-processing exception and **Purchases → Purchase History is
not declared** and the privacy manifest is unchanged. This changes if the
Lambda's `PurchaseDailyLimit` is set above 0: that keeps a one-way hash of
the original transaction id in a daily counter for a few days, and then
declare **Purchases → Purchase History** (not linked, not tracking, App
Functionality) in App Store Connect and add
`NSPrivacyCollectedDataTypePurchaseHistory` to `PrivacyInfo.xcprivacy`
before turning it on. If you would rather be conservative now, declare it
anyway; over-declaring only adds a line to the store page.

## Privacy policy wording (hosted page, plateau-beta repo)

The hosted policy (`https://meshurement.com/privacy`)
currently mentions AI only for "Analyze with AI on a comparison". Suggested
replacement paragraph:

> **AI helpers (optional, off until you turn them on).** Meshurement has
> two AI helpers, both behind one switch in Settings → Privacy. *Analyze*
> sends a numbers-only summary of a comparison or test result (signal
> levels, counts, distances, the names you gave your antennas and radio
> setups, and any question you type) when you tap Analyze. *Plan a test*
> sends the request you type on the Ask screen, with the names of your saved
> setups and range settings, when you tap Next; picking a test from the list
> sends nothing, and with the switch off the app reads your request on the
> phone. Both go to our server and on to Anthropic, which writes the reply.
> Positions, routes, the base location, radio ids and keys are never sent.
> On iPhone with Pro, each request also carries proof that it comes from a
> genuine copy of the app (Apple App Attest) and the App Store's signed
> record of your Pro purchase; our server checks them and does not pass
> them to Anthropic or store the purchase record. Our server keeps only a
> random install id or the app's attestation key id with a request count,
> for up to about 34 days, and the attestation key (an id and a public key)
> until 90 days after it was last used, to enforce usage limits; it does
> not store what you sent.

## In-app text already updated

- Settings → Privacy, the "AI helpers" switch (`lib/ui/screens/privacy_screen.dart`).
- The consent sheet (`showAiConsentSheet` in `lib/ui/widgets/ai_analysis_card.dart`).
- Both, and the About note (`_aiDataNote`), say since 2026-11-20 that on
  iPhone with Pro an app check (App Attest) and the purchase record go to
  our server only.

Still saying "only when you tap Analyze" (owned by other changes): the
welcome flow's privacy page (`lib/ui/screens/onboarding/welcome_flow.dart`),
the About note (`_aiDataNote` in `lib/ui/screens/about_screen.dart`) and the
Ask screen's fine print (`lib/ui/screens/guided/ask_screen.dart`, which
should become conditional on the switch and name Anthropic).
