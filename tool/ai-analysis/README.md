# AI session analysis backend

> **Being retired.** The app has no AI since 1.2.0 (Andy, 2026-12-11). This
> backend stays up for people still on 1.0 to 1.1.1 and is removed 30 days
> after 1.2.0 is live: the stack, the Secrets Manager secret, the logs and
> its Anthropic key. Ask Andy on the day before deleting anything.

A small AWS Lambda (Python 3.12, Function URL) that receives the app's
numbers-only digest of a comparison, asks **Claude Haiku 5.5**
(`claude-haiku-5-5`) to write the narrative, and returns strict JSON:

```json
{ "headline": "...", "bullets": ["..."], "caveats": ["..."], "next_step": "...", "model": "claude-haiku-5-5" }
```

The Anthropic key lives in AWS Secrets Manager, never in the app or a
Lambda environment variable. Every request must carry the shared app token
(`X-App-Token`, see [App token](#app-token)); without it the answer is 401
and nothing is counted or spent. The handler validates the digest (<= 32 KB,
known schema, rejects any coordinate-like field or value, node ids, keys),
enforces quotas in DynamoDB in two lanes (see [Verified access](#verified-access):
an iOS build that proves a genuine app and a Pro purchase gets per-key
quotas and the main budget; everything else gets a small legacy lane), and
logs counts only (token counts, status codes; never digest bodies).

The same Function URL also serves the Guided test's **plan** route (below):
a body with `"kind": "plan"` is a plan request; a body without `kind` is a
digest and is handled exactly as before.

## Plan route (Guided test)

`lib/services/guided/plan_intent_parser.dart` (`AiPlanIntentParser`) turns
the sentence typed on the Ask screen into a plan intent. The model only fills
the intent: it never sees node ids, keys or positions and never emits a
radio command (design: `docs/design/guided-test/README.md` §8). Same
headers as an analysis (`X-App-Token`, `X-Device-Id`, `X-App-Version`),
same consent switch in the app (off: the app parses the text on the phone
and sends nothing; the Ask screen offers the consent sheet once), and **one plan request costs one analysis** of the
device's daily and monthly quotas and the global budget. Replies are never
cached (the text differs every time).

Request:

```json
{ "kind": "plan",
  "text": "test the stock whip vs the 5.8 dBi fiberglass twice, 20 minute walks",
  "templates": [ { "id": "antennas", "chip": "Compare antennas",
                   "variantsMean": "antenna names, e.g. \"Stock whip\"" }, "..." ],
  "protocol": "meshtastic",
  "rigNames": ["Stock whip", "5.8 dBi fiberglass"],
  "presets": { "LONG_FAST": "Long Fast", "MEDIUM_FAST": "Medium Fast" },
  "limits": { "minVariants": 2, "maxVariants": 4,
              "minRouteMinutes": 5, "maxRouteMinutes": 60 } }
```

Checks (400 otherwise): `text` 1 to 500 characters with no coordinate-like
pair; up to 10 templates of short strings (absent: the app's five);
`rigNames` and `presets` (a list or an id-to-name object) up to 40 short
entries; the same forbidden-field and coordinate scan as a digest over the
whole body. The app itself refuses to send a text that matches the
coordinate pattern or is over 500 characters, and falls back to its
keyword parser.

Reply (200):

```json
{ "intent": { "template": "antennas", "side": "mobile",
              "variants": ["Stock whip", "5.8 dBi fiberglass"],
              "repeat": true, "route": { "kind": "walk", "minutes": 20 },
              "question": "test the stock whip vs ..." },
  "confidence": 0.92, "clarification": null, "model": "claude-haiku-5-5" }
```

The model answers through a forced tool call (`fill_plan_intent`,
`max_tokens` 300, a few hundred input tokens) and the handler re-validates:
template id known, `side` in mobile/base (radios always mobile), 2 to 4
unique variants (reach: exactly one), TX power variants 0 to 30, route
minutes clamped to the limits, confidence clamped to 0 to 1, clarification
≤ 200 characters or null; `question` echoes the text. A reply that fails
these is a 502 `{"error": "plan failed"}` with the quota refunded, like a
failed analysis; 429 is the same shape as for analyses. Logs carry token
counts, the template id and the variant count only.

## Guided-test digest (Result screen)

The Guided test's Result screen has its own AI card. It sends the plan's
numbers-only digest (`PlanAnalysisResult.digest`, built by
`lib/services/guided/plan_analysis.dart`, run through the app's location
scrubber first) through the same `AiAnalysisClient` path, consent and
cache, with `"kind": "guidedTest"` at the top level:

```json
{ "schema": 1, "kind": "guidedTest",
  "template": "antennas", "side": "mobile", "repeat": false,
  "routeMinutes": 12, "protocol": "meshtastic",
  "question": "which antenna gets me further up the hill",
  "variants": [ { "name": "Stock whip", "sessions": 1, "presets": ["MEDIUM_FAST"],
                  "pingsTotal": 20, "pingsOk": 15, "pingFailures": {"timeout": 5},
                  "snrMedianDb": 4.5, "farthestAckM": 840, "firstMissM": 640,
                  "heardOutToM": 1040, "farthestWalkedM": 1200, "pingsImplicit": 0,
                  "ackRate300to1000mPct": 75.0,
                  "successPerBand": [{"fromM": 0, "toM": 250, "ok": 5, "total": 5}, "..."],
                  "airtimePerPingMs": 180.0, "routeMatchPct": 91.0, "..." },
                "..." ],
  "comparisons": [ { "a": "Stock whip", "b": "5.8 dBi fiberglass",
                     "meaning": "delta is B minus A; positive means B is stronger",
                     "cellMeters": 50, "cellsMatched": 38, "snrMedianDeltaDb": 3.5,
                     "pctBBetterBy3Db": 55.0, "pctABetterBy3Db": 10.0,
                     "rssiMedianDeltaDb": 3.0 } ],
  "appReading": { "headline": "...", "fairness": "...", "nextStep": "...",
                  "dataNotes": [], "winner": "5.8 dBi fiberglass" } }
```

Validation (400 otherwise): known keys only at every level (top level,
each variant, each band, each comparison, `appReading`; the variant keys
are `SideStats.toJson` plus the per-setup range figures), `schema` 1, 1 to
4 variants each with a `name`, up to 3 comparisons, `question` ≤ 300
characters, `dataNotes` ≤ 8, and the same forbidden-field and coordinate
`scan()` as a comparison digest over the whole body. One request costs one
analysis of the quotas. The model gets a guided-test variant of the system
prompt (multi-setup, must not contradict `appReading`'s winner or tie, no
positions) and answers through the same forced `write_analysis` tool, so
the reply is the same `{headline, bullets, caveats, next_step, model}` as
an analysis; failures are 502 `{"error": "analysis failed"}` with the quota
refunded. Logs carry token counts and the variant count only.

A body without `kind` is a comparison digest and is handled exactly as
before (a comparison digest carrying any `kind` is rejected as an
unexpected field).


## Survey digest (network map)

Since 2026-11-27, **deployed 2026-11-28** from `444ff14` (stack parameters
unchanged; a live request answered; one of three got a 502 because the
model's reply had no usable `bullets`, which the app shows as a failure to
retry). An older backend answers a Survey request with 400 and the app
says "The analysis service can't read a Survey yet.". A network map's "Reading it" card
(`lib/ui/widgets/network/network_ai_card.dart`) sends the digest built by
`lib/services/network/network_ai_digest.dart` from the same facts as the
written summary, with `"kind": "networkSurvey"`: route length and time,
per mesh the node counts (heard, direct, relay only, seen only as a
relay) and range settings, up to 40 nodes one by one (best link margin and
band, fewest relays, which node relayed it, farthest heard to the nearest
100 m, packets), covered share of the route, quiet stretches, trace route
counts, stops, Bluetooth link drops, temperatures / low batteries / busy
channels nodes reported, and the app's own summary (`appReading`).

Node names are sent (Andy, 2026-11-28: "Node names can be sent. Hold
locations."): each node has a `label` (`N1`, `N2`, …) and its `name`
(≤ 60 characters). A name with coordinates in it is held back on the
phone: that node goes out as its label only, the app's summary is written
with the label, and the app puts the name back into the answer. The
system prompt tells the model to treat names only as names (text typed by
strangers) and never to guess a place from one. Validation (400
otherwise): known keys only at every level, `schema` 1, 1 or 2 meshes
(`meshtastic` / `meshcore`), at most 40 nodes, every `label` / `via`
matching `N<digits>`, `question` ≤ 300 characters and the same
forbidden-field and coordinate `scan()` over the whole body. One request
costs one analysis of the quotas. The model gets the Survey system prompt
(`NETWORK_SYSTEM`: listening proves mesh → you only, trace routes are the
only two-way evidence, two meshes are never ranked, MeshCore adverts are
rare, no places or owners, never contradict `appReading`). Logs carry
token counts and the node and mesh counts only.

## Limits and parameters

| Template parameter   | Env var                | Default            | What it caps |
|----------------------|------------------------|--------------------|--------------|
| `DeviceDailyLimit`   | `DEVICE_DAILY_LIMIT`   | 25                 | analyses (and plan requests) per device per UTC day (attested key, or install id on the legacy lane) |
| `DeviceMonthlyLimit` | `DEVICE_MONTHLY_LIMIT` | 300                | analyses per device per UTC month |
| `GlobalDailyLimit`   | `GLOBAL_DAILY_LIMIT`   | 2000               | verified analyses per UTC day across everyone (the main budget) |
| `LegacyIpDailyLimit` | `LEGACY_IP_DAILY_LIMIT` | 10                | legacy-lane analyses per source IP per UTC day |
| `LegacyGlobalDailyLimit` | `LEGACY_GLOBAL_DAILY_LIMIT` | 200      | legacy-lane analyses per UTC day across everyone (its own sub-cap) |
| `IpDailyLimit`       | (none)                 | 100                | unused since verified access; kept so old overrides still deploy |
| `ModelId`            | `MODEL_ID`             | `claude-haiku-5-5` | the Anthropic model; change it with a parameter override, not a code edit |

The verified-access parameters (lane switch, purchase cap, Apple ids,
alarm) are in [Verified access](#verified-access).

On the **legacy lane** the device is the app's random install id
(`X-Device-Id`) and the IP is the Function URL's
`requestContext.http.sourceIp`. Each request takes the device's daily
count, then its monthly count, then the IP's daily count, then the legacy
global count, all or nothing: if a later counter is full, the ones already
taken are refunded, so a device over its own limit never burns the shared
budget, and a failed analysis (502) refunds them all. Counters are DynamoDB
items (`dev#<id>#YYYY-MM-DD`, `devm#<id>#YYYY-MM`,
`ip#<address>#YYYY-MM-DD`, `legacy#YYYY-MM-DD`) with a TTL a few days
after the day or month ends. The **verified lane** counts `key#<key>#day`,
`keym#<key>#month`, optionally `pur#<hash>#day`, then `global#day`.

A cap answers HTTP 429:

```json
{ "error": "monthly limit reached", "reason": "monthly",
  "message": "You've used this month's 300 analyses; more on the 1st (UTC)." }
```

`reason` is `daily`, `monthly`, `ip`, `global`, `legacy` (the legacy
sub-cap) or `purchase` (the optional per-purchase cap); `message` is the
line the app shows (it falls back to its own text for the reason, and
older app builds just read the status). `error` keeps its old wording.

## App token

A shared secret between the app and the function. It is not a strong
credential (it ships inside every app binary), but it stops anyone who only
has the public Function URL from spending the budget, and it can be rotated
by changing it in both places. Since verified access the token alone only
reaches the small legacy lane; the main budget needs App Attest and a Pro
purchase (below).

Make one (keep it out of git; a password manager is a good home):

```bash
openssl rand -hex 32
```

Function side: the `AppToken` stack parameter becomes the `APP_TOKEN`
environment variable. With no `APP_TOKEN` the function refuses every
request (fail closed).

App side: the token is read at build time from
`--dart-define=AI_APP_TOKEN=...` (`aiAppToken` in
`lib/services/ai_analysis.dart`), never from a committed literal. A build
without it makes no AI request at all: the Ask screen parses on the phone,
and the AI cards show "AI analysis is unavailable." A 401 or 403 from the
function shows the same.

```bash
# Debug run on the phone
flutter run --dart-define=AI_APP_TOKEN="$AI_APP_TOKEN"
```

TestFlight (`cd ios && fastlane beta`): the lane compiles Dart with
`flutter build ios`, and Xcode's archive reuses the defines that command
writes into `Generated.xcconfig` (`DART_DEFINES`), so the token only has to
be added there. Put `AI_APP_TOKEN=...` in `ios/fastlane/.env` (git-ignored,
next to the App Store Connect key) and add one argument to the
`sh("flutter", "build", "ios", ...)` call in `ios/fastlane/Fastfile`:

```ruby
sh("flutter", "build", "ios", "--release", "--no-codesign",
   "--build-number=#{build}",
   "--dart-define=AI_APP_TOKEN=#{ENV.fetch("AI_APP_TOKEN")}")
```

(`ENV.fetch` makes the lane fail early rather than upload a build without
AI.) Builds made before the token existed send no `X-App-Token`, so they
lose AI analysis once the function is redeployed with it.

## Verified access

Since 2026-11-20 (code; not deployed yet). The shared `X-App-Token` ships
inside every binary, so on its own it only proves someone has the app
file. The function now has two lanes:

* **Verified**: an iOS build proves it is a genuine copy (Apple **App
  Attest**: a Secure Enclave key attested once, an assertion per request)
  and that the user holds Pro (the **StoreKit 2 signed transaction**, JWS,
  of the yearly subscription or the lifetime purchase). Quotas count per
  attested key, against the main `GlobalDailyLimit`.
* **Legacy**: anything with only the token (iOS builds before this,
  Android, a phone that cannot attest, Apple's attestation service down, a
  Pro purchase the app hasn't seen yet). Quotas count per install id and
  per IP against `LegacyGlobalDailyLimit`, a sub-cap of its own: the legacy
  lane can never use up the main budget. `LegacyEnabled=false` turns it off
  (403 `{"reason": "legacy_off"}`, which older apps show as "AI analysis is
  unavailable.").

Code: `attest.py` (verification, pure functions, roots passed in),
`handler.py` (routes, DynamoDB, quotas), `certs/` (pinned roots),
`tests/test_verified.py`. App: `lib/services/ai_access.dart`
(`AiAccess`), `ios/Runner/AppAttestBridge.swift` (channel
`mesh_analyzer/attest`), `ProEntitlement.proofOfPurchase`.

### Requests

Every request still carries `X-App-Token` (401 without it) and the old
headers. The verified lane adds three body kinds; the inner request is
unchanged, sent as text, so the assertion can sign its exact bytes.

1. Challenge (single use, `ChallengeTtlSec`, per-IP cap
   `ChallengeIpDailyLimit`; no quota, no `X-Device-Id` needed):

   ```json
   { "kind": "attest_challenge" }
   → 200 { "challenge": "<43 chars, base64url of 32 random bytes>", "expiresIn": 300 }
   ```

2. Attest a new key (once per install; needs its own challenge):

   ```json
   { "kind": "attest", "keyId": "<DCAppAttestService key id, base64>",
     "challenge": "<challenge>", "attestation": "<attestation object, base64>" }
   → 200 { "ok": true, "environment": "production" }
   ```

   The app passes `clientDataHash = SHA256("meshurement-attest-v1\n" + challenge)`
   to `attestKey`. Checks (Apple, "Validating apps that connect to your
   server"): CBOR `fmt` `apple-appattest`; `x5c` chains to the Apple App
   Attestation Root CA; the credential certificate's extension
   1.2.840.113635.100.8.2 holds `SHA256(authData || clientDataHash)`;
   `SHA256(public key point) == keyId`; RP ID hash =
   `SHA256("<AppleTeamId>.<BundleId>")`; counter 0; aaguid `appattest` + 7
   zero bytes (production) or `appattestdevelop` only with
   `AllowDevelopmentAttest=true`; credential id = key id. 403
   `{"reason": "attest_invalid"}` otherwise, 409 `attest_exists` for a key
   already stored, 403 `attest_challenge` for an unknown, used or expired
   challenge.

3. A verified request (one fresh challenge each):

   ```json
   { "kind": "verified", "keyId": "...", "challenge": "...",
     "assertion": "<assertion, base64>",
     "purchase": "<Transaction.jwsRepresentation>",
     "request": "<the plain request body, exactly as it would be sent alone>" }
   → whatever the inner request gets (200 analysis or plan, 400, 429, 502)
   ```

   `clientDataHash = SHA256("meshurement-ai-v1\n" + challenge + "\n" +
   purchase + "\n" + request)` (UTF-8), so the assertion binds the
   challenge, the purchase proof and the body. Checks: challenge consumed
   (atomic delete); key known (else 403 `attest_unknown_key`: the app
   makes and attests a new key once and retries); RP ID; counter strictly
   above the stored one (conditional update, so a replay or a race loses);
   ECDSA P-256 signature with the stored key over
   `SHA256(authenticatorData || clientDataHash)` as the message (the
   prehashed form is also accepted and logged as `sig=prehashed` until a
   real device shows which one it produces: both need the attested key);
   then the JWS: `alg` ES256, `x5c` chains to Apple Root CA - G3 with
   Apple's marker extensions on the leaf (1.2.840.113635.100.6.11.1) and
   intermediate (1.2.840.113635.100.6.2.1), checked at the JWS's
   `signedDate` (as Apple's own library does), signature valid, `bundleId`
   = `BundleId`, `productId` = `<BundleId>.pro.yearly` or `.pro.lifetime`,
   no `revocationDate`, `environment` Production or (with
   `AllowSandboxPurchases=true`, the default: TestFlight and App Review
   purchases are Sandbox) Sandbox, and for the subscription `expiresDate`
   + `PurchaseGraceHours` in the future. A bad purchase answers 403
   `{"reason": "purchase", "message": "Couldn't confirm your Pro purchase.
   Open Meshurement Pro and tap Restore Purchases."}`; the app first
   refreshes its entitlements once and retries with a newer transaction,
   then shows that line. Other `attest_*` failures make the app resend the
   request on the legacy lane, so users never see an attestation error.

   The envelope may be up to 48 KB; the inner request keeps its 32 KB limit.

A backend from before this answers the challenge with 400 ("unexpected
fields: kind", nothing counted), and the app then sends the plain request
and stops asking for an hour, so new app builds work against the old
function and old builds against the new one (legacy lane).

### DynamoDB items (same table, all with the `expires` TTL)

| Item id | Attributes | Lifetime |
|---------|-----------|----------|
| `chal#<challenge>` | `exp` (epoch s) | deleted when used; TTL `exp` + 1 h (TTL deletion is lazy, so `exp` is checked) |
| `akey#<sha256 key id, hex>` | `pub` (base64 X9.62 point), `sign_count`, `env`, `first_seen`, `last_seen` | `KeyTtlDays` (90) after the last use; the app re-attests after that |
| `key#<key>#YYYY-MM-DD`, `keym#<key>#YYYY-MM` | `cnt` | as the device counters |
| `pur#<hash>#YYYY-MM-DD` | `cnt` | only when `PurchaseDailyLimit` > 0; the hash is `SHA256("meshurement-purchase\n" + originalTransactionId)`, first 32 hex chars |
| `global#YYYY-MM-DD` / `legacy#YYYY-MM-DD` | `cnt` | main / legacy budget |
| `chalip#<ip>#YYYY-MM-DD` | `cnt` | challenge cap per IP |

The JWS is never stored or logged; logs carry the rejection reason code,
the signature form, the purchase environment and the product suffix.

### Parameters

| Template parameter | Env var | Default | Meaning |
|--------------------|---------|---------|---------|
| `LegacyEnabled` | `LEGACY_ENABLED` | `true` | serve token-only requests at all |
| `LegacyIpDailyLimit` | `LEGACY_IP_DAILY_LIMIT` | 10 | legacy analyses per IP per UTC day |
| `LegacyGlobalDailyLimit` | `LEGACY_GLOBAL_DAILY_LIMIT` | 200 | legacy analyses per UTC day, everyone |
| `GlobalDailyLimit` | `GLOBAL_DAILY_LIMIT` | 2000 | verified analyses per UTC day, everyone |
| `PurchaseDailyLimit` | `PURCHASE_DAILY_LIMIT` | 0 (off) | verified analyses per purchase per day across its installs; on = a hash of the transaction id is kept (privacy answers change, `docs/app-privacy-answers.md`) |
| `PurchaseGraceHours` | `PURCHASE_GRACE_HOURS` | 24 | a subscription transaction is accepted this long past `expiresDate` |
| `AllowSandboxPurchases` | `ALLOW_SANDBOX_PURCHASES` | `true` | accept Sandbox transactions (TestFlight, App Review) |
| `AllowDevelopmentAttest` | `ALLOW_DEVELOPMENT_ATTEST` | `false` | accept development-environment App Attest keys (only needed if a build is ever signed with `appattest-environment = development`); turning it off again locks existing development keys out |
| `AppleTeamId` | `APPLE_TEAM_ID` | `P68H74992L` | App ID prefix for the RP ID |
| `BundleId` | `BUNDLE_ID` | `com.andybrunker.meshAnalyzer` | App ID, JWS `bundleId`, product ids |
| `ChallengeTtlSec` | `CHALLENGE_TTL_SEC` | 300 | challenge lifetime |
| `ChallengeIpDailyLimit` | `CHALLENGE_IP_DAILY_LIMIT` | 500 | challenges per IP per day |
| `KeyTtlDays` | `KEY_TTL_DAYS` | 90 | attested key kept this long after last use |
| `AlarmEmail` | (SNS) | empty | email subscribed to the budget alarms (confirm the AWS mail); empty = no subscriber |
| `AlarmThresholdPct` | (alarms) | 80 | alarm when a lane's global budget reaches this % |

Alarms: after each global counter bump the handler prints a CloudWatch
Embedded Metric Format line, metric `Meshurement/AI` `GlobalDailyUsedPct`
with dimension `Lane` = `main` or `legacy` (100 when the cap refuses a
request). `MainBudgetAlarm` and `LegacyBudgetAlarm` fire at
`AlarmThresholdPct` (maximum over 5 minutes) and notify the
`BudgetAlarmTopic` SNS topic.

When Anthropic refuses our credentials (the SDK's `AuthenticationError`
or `PermissionDeniedError`, HTTP 401 or 403, on any route: comparison,
guided-test digest or plan) the handler also prints an EMF line with
metric `Meshurement/AI` `UpstreamAuthFailure` = 1 (Count, no dimensions,
nothing about the user). `UpstreamAuthAlarm` fires on a sum of 1 or more
in 5 minutes and notifies the same topic, so the `AlarmEmail` address
hears about an expired or revoked key on the first failed request. The
request itself is unchanged: 502, quota refunded, the `upstream_error`
log line. The alarm goes back to OK after 5 quiet minutes, so a dead key
on a busy day can mail more than once. Other upstream failures (rate
limits, 5xx, timeouts, bad model output) don't count.

`cryptography` and `cbor2` are new dependencies (`requirements.txt`; both
publish manylinux aarch64 wheels, so `sam build` on the Mac packages them
for the arm64 runtime; use `sam build --use-container` if it ever picks a
macOS wheel). They are imported only on the verified routes, so legacy
requests don't pay for them on a cold start.

### Pinned roots (`certs/`)

PEM text, named `.crt` because `tool/publish_source.sh` refuses `*.pem`.
Public certificates, downloaded 2026-11-20:

| File | Source | SHA-256 fingerprint |
|------|--------|---------------------|
| `Apple_App_Attestation_Root_CA.crt` | https://www.apple.com/certificateauthority/Apple_App_Attestation_Root_CA.pem | `1C:B9:82:3B:A2:8B:A6:AD:2D:33:A0:06:94:1D:E2:AE:4F:51:3E:F1:D4:E8:31:B9:F7:E0:FA:7B:62:42:C9:32` |
| `AppleRootCA-G3.crt` | https://www.apple.com/certificateauthority/AppleRootCA-G3.cer (DER, converted with `openssl x509 -inform DER`) | `63:34:3A:BF:B8:9A:6A:03:EB:B5:7E:9B:3F:5F:A7:BE:7C:4F:5C:75:6F:30:17:B3:A8:C4:88:C3:65:3E:91:79` |

Check one with `openssl x509 -in certs/<file> -noout -fingerprint -sha256`.

### App side

* iOS, not demo, with a Pro transaction: `AiAccess` (behind both
  `HttpAiAnalysisGateway` and `HttpPlanIntentGateway`) asks for a
  challenge, attests a key the first time (key id in SharedPreferences
  `ai_attest_key_v1`; not secret, useless off this phone's Secure
  Enclave), then sends the envelope. Key lost (reinstall, restore to
  another phone: `invalidKey`, or the server says `attest_unknown_key`):
  a new key once. Apple's service down (`serverUnavailable`): plain
  request now, the same key kept for a retry (`ai_attest_pending_key_v1`),
  no verified attempt for an hour. Unsupported (simulator, old hardware):
  plain requests.
* No transaction (no purchase yet, the store not refreshed since launch,
  Pro forced by `PRO_OVERRIDE` in a debug build): plain request.
* Demo mode: no network call at all. Analyze shows a canned answer
  labelled "Sample analysis (demo)" (`DemoAiAnalysisGateway`, never
  cached) and a typed plan request is read by the keyword rules.
* Android: plain requests (legacy lane). The equivalent (Play Integrity +
  Play Billing purchase token via the Android Publisher API) is in
  `docs/design/android/README.md` §6 and not built.
* The app entitlement `com.apple.developer.devicecheck.appattest-environment`
  = `production` (`ios/Runner/Runner.entitlements`). TestFlight and App
  Store builds always attest in production; with this value debug builds
  on a phone do too, so `AllowDevelopmentAttest` stays off.

### Rollout

1. **Developer portal** (Andy): Certificates, Identifiers & Profiles →
   Identifiers → `com.andybrunker.meshAnalyzer` → enable **App Attest** →
   Save. Automatic signing then regenerates the profiles (the fastlane
   lane already passes `-allowProvisioningUpdates`); a development build
   to a phone needs Xcode to refresh its profile once (open the project,
   Signing & Capabilities shows "App Attest").
2. **Deploy the function with the legacy lane on** (defaults keep it on):

   ```bash
   cd tool/ai-analysis
   sam build
   sam deploy --no-confirm-changeset --parameter-overrides \
     DeviceDailyLimit=25 DeviceMonthlyLimit=300 GlobalDailyLimit=2000 \
     LegacyEnabled=true LegacyIpDailyLimit=10 LegacyGlobalDailyLimit=200 \
     AlarmEmail=<you@example.com> ModelId=claude-haiku-5-5
   ```

   Confirm the SNS subscription email. Current app builds keep working
   (legacy lane, now 10 per IP and 200 a day for all of them together:
   raise `LegacyGlobalDailyLimit` for the transition if TestFlight
   testers on older builds hit it).
3. **Ship the app build** (TestFlight, then App Store 1.0).
4. **Test end to end on a real iPhone** (App Attest does not work in the
   simulator): a TestFlight or development build, AI helpers on, buy Pro
   with a sandbox account (Settings → Developer → Sandbox Apple Account on
   the phone, or the TestFlight purchase sheet), compare two sessions,
   Analyze. In CloudWatch Logs expect `attest ok environment=production`
   once, then `verified sig=message purchase_env=Sandbox product=yearly`
   and `ok lane=verified`. If the line says `sig=prehashed`, tell the
   developer (the accepted forms can then be narrowed to that one). Also
   try: the plan parser (typed request), Restore Purchases after deleting
   and reinstalling the app (a new key is attested), and airplane mode
   during Analyze (plain error text, no crash).
5. **Later, tighten**: once the App Store build has been out a while,
   lower `LegacyGlobalDailyLimit`, and when nothing needs it (Android has
   its own verified path, or Android AI is paused) set
   `LegacyEnabled=false`.

**Rollback**: redeploy with `LegacyEnabled=true` and a larger
`LegacyGlobalDailyLimit` (new builds fall back to the legacy lane by
themselves whenever a verified attempt fails), or redeploy the previous
commit's `handler.py` and template: the app sees 400 on its challenge and
sends plain requests. Nothing in the app needs to change for either.

## Deploy (you run this; nothing here creates AWS resources by itself)

Before the first deploy (or the first one after 2026-11-04), store the
Anthropic key in Secrets Manager:

```bash
aws secretsmanager create-secret --region us-west-2 \
  --name mesh-analyzer-ai/anthropic-api-key \
  --secret-string 'sk-ant-...'
# note the ARN it prints
```

First deploy:

```bash
cd tool/ai-analysis
sam build
sam deploy --guided   # region: us-west-2
```

Answer the prompts: stack name `mesh-analyzer-ai`, region `us-west-2`,
allow SAM to create IAM roles, and "Function may not have authorization
defined, is this okay?" **y** (the Function URL is public; the app token
and the quotas protect it). For `AnthropicSecretArn` paste the secret's
ARN, for `AppToken` the token from [App token](#app-token) (the parameter
is `NoEcho`). Take the defaults for the limits and model (table above).

Later deploys (non-interactive; the stack keeps the stored secret ARN and
app token because they are not overridden):

```bash
cd tool/ai-analysis
sam build
sam deploy --no-confirm-changeset \
  --parameter-overrides DeviceDailyLimit=25 DeviceMonthlyLimit=300 GlobalDailyLimit=2000 LegacyIpDailyLimit=10 LegacyGlobalDailyLimit=200 ModelId=claude-haiku-5-5
```

`--parameter-overrides` on the command line replaces the
`parameter_overrides` line in your local (git-ignored) `samconfig.toml`, so
list every limit you want. To keep them there instead, set that line to
`parameter_overrides = "DeviceDailyLimit=\"25\" DeviceMonthlyLimit=\"300\" IpDailyLimit=\"100\" GlobalDailyLimit=\"2000\" ModelId=\"claude-haiku-5-5\""`
and run `sam deploy --no-confirm-changeset`. Changing the model is the same
command with another `ModelId`.

The stack output `FunctionUrl` is the endpoint. Put it in
`lib/utils/constants.dart`:

```dart
static const String? aiAnalysisUrl = 'https://xxxxxxxx.lambda-url.us-west-2.on.aws/';
```

While it is `null` the app hides the whole feature and makes no request.
Also set `AppConstants.supportEmail` if you want "Report a problem" to open
Mail instead of the support page.

### Anthropic key

The stack passes only the secret's ARN (`ANTHROPIC_SECRET_ARN`) and grants
the function `secretsmanager:GetSecretValue` on that one secret; the key is
never a Lambda environment variable, so `GetFunctionConfiguration` and the
console do not show it. The handler reads either a bare key or
`{"ANTHROPIC_API_KEY": "..."}`. To rotate it:

```bash
aws secretsmanager put-secret-value --region us-west-2 \
  --secret-id mesh-analyzer-ai/anthropic-api-key --secret-string 'sk-ant-...'
```

A warm function keeps the old key until it is recycled; redeploy (or
change any setting) to pick up the new one at once. `ANTHROPIC_API_KEY` as
an environment variable is still read when no ARN is set, for local runs
only.

**Migrating the stack from before 2026-11-04** (it had the key as the
`AnthropicApiKey` parameter / `ANTHROPIC_API_KEY` variable): create the
secret above, then deploy once with the new parameters, which removes the
old variable:

```bash
sam build
sam deploy --no-confirm-changeset --parameter-overrides \
  AnthropicSecretArn=arn:aws:secretsmanager:us-west-2:...:secret:mesh-analyzer-ai/anthropic-api-key-xxxxxx \
  AppToken=<token> \
  DeviceDailyLimit=25 DeviceMonthlyLimit=300 IpDailyLimit=100 GlobalDailyLimit=2000 ModelId=claude-haiku-5-5
```

Then ship an app build made with the same token (see [App token](#app-token)).

Set a monthly spend limit in the Anthropic Console as a second backstop.

**The key expires.** The key in the secret since 2026-11-23 expires on
**2028-11-30**; replace it before then (new key in the Console,
`put-secret-value` above, then redeploy or change any setting so warm
functions drop the old one). The previous key expired between 2026-11-10
and 2026-11-16 and nobody noticed: every analysis came back as 502
"analysis failed" (the app's "The analysis service is having trouble") until
2026-11-23. In CloudWatch Logs the sign is
`upstream_error type=AuthenticationError` after a `401 Unauthorized` from
api.anthropic.com. Since then `UpstreamAuthAlarm` emails the `AlarmEmail`
address on the first such failure (see Alarms under
[Parameters](#parameters)); an empty `AlarmEmail` means nobody is told.

## Cost

Claude Haiku 5.5 is $0.10 per million input tokens and $0.50 per million
output tokens for prompts up to 100,000 tokens (Anthropic pricing page,
https://platform.claude.com/docs/en/about-claude/pricing, which redirects
from docs.anthropic.com; read 2026-10-16. Check it before launch).

A report is roughly 1,500 input tokens (system prompt plus digest) and 400
output tokens (`max_tokens` is 700):

- 1,500 x $0.10 / 1M = $0.00015
- 400 x $0.50 / 1M = $0.0002
- about **$0.00035 per report**, i.e. about $0.35 per 1,000 reports.

Worst case at the default caps: 2,000 analyses a day x ~$0.0005 (700 output
tokens) is about **$1 a day**, so the global cap bounds spend at roughly $30
a month even under abuse; the legacy lane's own cap (200 a day) adds at
most about $0.10 a day on top. One device at its limits costs at most about
1.3 cents a day (25 x ~$0.0005) and about 15 cents a month (300 x ~$0.0005). DynamoDB (on-demand) and the
Function URL are cents per month at this volume and inside the free tier.

**Lambda** (arm64, 1024 MB since 2026-11-24, was 256 MB): billed per
GB-second, about $0.0000133 per GB-s on arm64 plus $0.20 per million
requests (AWS Lambda pricing, us-west-2; check it before relying on it),
and the time spent waiting for Anthropic is billed too. An analysis that
takes ~8 s is 8 GB-s, about $0.0001 (0.01 cent; at 256 MB it was 2 GB-s),
still well under the ~$0.00035 Anthropic charges for it. 1,000 analyses a
month is ~8,000 GB-s, inside Lambda's monthly free allowance (400,000
GB-s) if the account has it. At the caps (2,200 analyses a day) it is
~530,000 GB-s a month, about $7 (or ~$2 after the free allowance), and
the absolute worst case, every request running to the 60 s timeout, is
~$53 a month (was ~$13 at 256 MB). Challenge and attest requests are
under 2 s each.

Why 1024 MB: Lambda's CPU share follows memory (256 MB is about 0.15 of a
vCPU). The first model request in a fresh execution environment imports
the `anthropic` SDK (pydantic, httpx and ~3,000 modules; `sam build`
ships no `.pyc` files and `/var/task` is read-only, so every cold start
compiles them from source) and on 2026-11-24 that took ~26 s between the
`verified` log line and Anthropic's reply (an instant 401 among them);
a warm plan request took 1 s. On this Mac the import takes ~1.5 to 2 s
from source and ~0.6 s with bytecode, so at 1024 MB (4x the CPU) the cold
start should drop to roughly 6 to 7 s. Each cold start now logs
`client_ready import_ms=… secret_ms=… create_ms=…` and every model call
`upstream_ms=…` (durations only), so the next slow request shows which
step it was. If it is still slow, shipping precompiled bytecode (a
makefile build that runs `compileall --invalidation-mode unchecked-hash`
with Python 3.12) would cut the import by about two thirds.

## Tests

```bash
cd tool/ai-analysis
python3 -m pip install pytest botocore cryptography cbor2
python3 -m pytest
# or, without installing anything:
uv run --python 3.12 --with pytest --with boto3 --with anthropic \
  --with cryptography --with cbor2 python -m pytest -q
```

The Anthropic client and DynamoDB are faked; no network, no AWS, no API key.
`tests/test_verified.py` replaces Apple's roots with test CAs made by
`tests/apple_fakes.py` (App Attest attestations and assertions, StoreKit
JWS), so no Apple service or real device is needed either.
