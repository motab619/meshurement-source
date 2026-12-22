# Network Mode: implementation plan

> Since 1.2.0 (2026-12-11) every feature is free and there is no AI in the
> app: the Pro, paywall, Play Billing and AI parts below are history.

Status: **built 2026-11-20** (phases 1–4 on `field-build-nov13`, untested on hardware; Phase 5 became the `.meshlog` of docs/design/test-mesh/requirements.md; the D6 share card was built the same day: `network_card.dart`, `network_share_card.dart`, `network_share_sheet.dart`). Plan of 2026-10-22, from the Network Mode handoff (same date). All decisions (D1–D6, §4) made 2026-10-22; ready to build in phase order after the beacon-kinds PR.

## 0. Summary

Network Mode fits the code better than the handoff assumes in one place and worse in two:

- **Better:** "Continue from a previous drive" maps directly onto the existing CoverageMap → Sessions hierarchy. A *network map* is a coverage map with no base; continuing a drive is just a new session in that map. No session-to-session lineage needed.
- **Worse (policy):** the mobile has to leave MeshTest to hear the mesh at all, so Network Mode runs on the community's channel, which is usually the public one. Passive capture is fine. Auto-traceroute is the app transmitting on the public channel; allowed for Network Mode as a new use case (**D1**, decided).
- **Worse (RF):** "only direct receptions count" would throw away most of what you hear on a real mesh. A relayed packet is still a direct RF reception, from the *relay* rather than the sender. Attribution needs `relay_node` (**D2**).

Sequencing: Network Mode Phase 1 changes `packet_events` and `PacketProcessor`, and so does the beacon-kinds PR (schema v7, `source_kind`). Build Network Mode on top of it (schema v8). The traceroute API it needs is the one the Traceroute probe PR (next-steps item 3) builds, so build it once there.

## 1. Facts from the code and firmware that shape this

1. **MeshTest is on its own frequency.** The frequency slot is hashed from the primary channel name, and Radio Setup sets `channelNum = 0` with primary "MeshTest" (`radio_profile_service.dart:37`, `meshtastic_radio.dart` `applyTestProfile`). A MeshTest radio hears none of the local mesh. Network Mode therefore needs the mobile back on the community channel/preset/slot, which means reconfiguring it (reboot) or restoring its backup.
2. **The phone only sees packets the radio can decrypt** (channel PSK match), and only the first copy of each (the router drops duplicates before the phone API). Strangers' PKI DMs and other channels' traffic are invisible. Coverage and density are lower bounds. *To confirm on hardware: whether firmware forwards undecodable packets to the phone at all.*
3. **Traffic is sparse on default settings.** On the public channel a node sends NodeInfo every 3 h, position every 15 min (less when stationary on 2.8) and device telemetry every 30 min. Away from busy routers, minutes of silence are normal. This is why the silence-timer traceroute matters, and why "covered route %" needs a defined time window (**D4**).
4. **`hops > 0` packets are dropped at ingest today** (`packet_processor.dart`, "Count relayed packets" setting). The handoff wants ingest to capture everything. That moves the relay filter from ingest to the queries/renderers, which changes Base Mode code paths (see §3, Phase 1).
5. **`MeshPacket.relay_node`** (firmware 2.6+) is the last byte of the node that transmitted what we heard. It isn't read yet (critique S3 already asks to store it).
6. **`coverage_maps.base_node_id` is NOT NULL.** A network map has no base. Making it nullable needs a drift `TableMigration` (SQLite rebuild), not an `ALTER`.
7. `PacketProcessor` feeds `OutOfRangeMonitor` and `RangeTestDetector`. Both are base-centric. Strangers' Range Test packets would trigger the "log this node's range test?" prompt in Network Mode, so Network sessions bypass the detector.

## 2. Decisions needed

**D1. Transmitting on the public channel: DECIDED 2026-10-22.** Allowed for Network Mode: it is a new use case, and listening and traceroutes on the mesh's own channel (public included) are part of it. Base Mode keeps its rule and still refuses to start on the public channel. Recorded in CLAUDE.md and the roadmap.

**D2. What counts as "heard" for painting: DECIDED 2026-10-22.** A `hops == 0` packet paints for `from`. A `hops > 0` packet paints for its **relay** when `relay_node` resolves to exactly one node heard directly in this map (1-byte match on the node number); otherwise it is stored but doesn't paint. A relayed packet's SNR is never attributed to its originator.

**D3. Tier: DECIDED 2026-10-22 (B adjusted).** Free: Network capture, map, tap popover, summary card with both KPIs (nodes per mile, covered route %), exports. Pro: density toggle (both renderings), tap-to-filter, rig/antenna comparison across Network drives, base-logger merge and report. Sessions store `recorded_with_pro` at start; drives recorded with Pro keep density and filter after Pro lapses (never lock data), drives recorded free never had them. Gate via `ProEntitlement.canCreate`/`canView` with new `ProFeature` values.

**D4. Covered route %: DECIDED 2026-10-22.** Route distance = sum of steps between consecutive GPS fixes, skipping fixes with accuracy worse than 50 m. A step is covered if its midpoint is within ±60 s and 250 m of a paintable reception (the density window, §4 Q2; 500 m until 2026-12-01, Andy: in mountains 500 m claims road a node doesn't reach). Stretches where the radio link was down (`radioLost`) or GPS had no usable fix are **unknown**: left out of the percentage, drawn grey dashed, and reported ("68% covered · 3% radio offline"). Nodes per mile or per km by locale. The per-drive card shows the drive; the network map header shows the combined figure across its drives (phase 4).

**D5. Getting the mobile onto the mesh: DECIDED 2026-10-22.** The mobile radio switches back and forth; no separate "Network" radio role. Start sheet: if the radio is already on a mesh channel, show its channel + preset and start with one tap. If it is in MeshTest, Start is disabled and it offers "Put this radio back the way it was" (backup restore, needs `feat/backups-redesign`) or "Public default" (LongFast for the region), each with a reboot warning. No channel editor (club channels are set up in the official app first). Starting a Base session with the radio off MeshTest offers Radio Setup.

**D6. Shared cards: DECIDED 2026-10-22.** The card shows both KPIs, unique node count, hop mix, duration, the user's rig and the coverage route image (no node positions). Strongest node appears without a name ("Strongest: 9.5 dB SNR, direct"). Per share: "Show node names" switch, **off every time** (not remembered), and "Hide start and end" privacy zone (first/last ~500 m of the route), **on by default**. Both affect only the shared image, never stored data, the in-app map or exports (CSV/GeoJSON keep names).

## 3. Phases (handoff §9), mapped to code

### Phase 1: ingest and session plumbing (schema v8, own PR: schema + protocol)

Radio layer:
- `ReceivedPacket` gains `to`, `hopStart`, `hopLimit` (raw; `hops` stays derived), `relayNode` (int?, null when unknown/pre-2.6). Filled in `receivedPacketFrom`.

Schema v8:
- `packet_events`: `from_node_num INTEGER` (mesh number, denormalised so exports and merges don't go through local ids), `to_node_num`, `hop_start`, `hop_limit`, `relay_node`, `radio_rx_time` (the radio's clock, for the merge). `source_kind` comes from the beacon PR (`passive` here).
- `sessions`: `recorded_with_pro BOOL` (D3), `mode TEXT DEFAULT 'base'` (`base | network`), `uuid TEXT` (for cross-device merge, backfilled), `channel_name`, `region`.
- `coverage_maps`: `kind TEXT DEFAULT 'base'`, `base_node_id` nullable (TableMigration).

Ingest:
- `PacketProcessor` records every non-stale packet while a session is active, relayed ones included. Base Mode keeps its current behaviour by filtering `hop_count = 0` in its queries and in the `OutOfRangeMonitor` call (unless "Count relayed packets" is on). This is the risky part for Base Mode: regression tests on the base map queries, stats, CSV v2 and `RangeStats` before anything else.
- Network sessions skip `RangeTestDetector`, `OutOfRangeMonitor` and `ActiveProbeService`; GPS background mode and the Live Activity are the same as Base Mode.
- `SessionManager.startNetworkSession(...)`: allowed on any channel (the `onPublicChannel` refusal stays for Base Mode); records mode, channel, preset, mobile rig (base rig null).

UI:
- Start sheet: mode choice (Base / Network, kept separate as the handoff says), D5 channel/preset row, rig picker (mobile only), "Continue a previous drive" = pick a network map, or "Start from scratch" = new network map.
- Node list: filter "My radios / Heard on drives", otherwise hundreds of strangers bury the base and mobile.

Gate: drive, then inspect raw rows (CSV v2 export with the new columns).

### Phase 2: map and popover

- Aggregate per 50 m cell (`CoverageInterpolation.cellMeters`): best paintable SNR, and per node: best SNR, min hops, last heard.
- Hue thresholds: whatever Base Mode uses when this ships. If link-margin colouring (next-steps item 4) lands first, use margin here too; one legend.
- Tap a cell → popover with the node rows (short name, SNR, hops, last heard). Each row is the tap-to-filter entry for Phase 4.
- Continued drives: earlier sessions in the same map render as the base layer.

### Phase 3: auto-traceroute, silence timer, stats

- `MeshRadio.traceroute(target, {hopLimit, timeout})` → `TracerouteResult` (route, `snrTowards`, routeBack, `snrBack`; quarter-dB, `INT8_MIN` = unknown). Built in the Traceroute probe PR and reused here.
- `NetworkProbeService`: silence timer from the last paintable reception; quiet window = 60 s scaled by `AirtimeModel` relative to LONG_FAST, user-overridable with the same inline explanation as slow presets; never below 30 s (official apps' client floor). Skips when the radio's channel utilisation is above 25%.
- Target: see §4 Q1. Path nodes are logged for hop analysis, never painted (handoff §3.2).
- Bonus: `snrTowards[0]` from a directly-heard target is how well *it* hears *us*. Store it; it's the start of the uplink story the base logger completes.
- Stats panel items 1–5 in the existing expander.

### Phase 4: density, filter, summary

- Legend toggle: Signal only / Signal + density. Density = unique paintable nodes per cell; saturation by default, blue shift as the alternate.
- Tap-to-filter from the popover and stats panel; clear-filter chip.
- Summary card: nodes per mile (per km by locale), covered route % (D4), unique nodes, strongest node, hop mix, duration, rig. Respect D6.

### Phase 5: base-side logger data contract

- The merge key is **`(from_node_num, mesh_packet_id)`**, not the packet id alone: ids are chosen by the sender, so the same transmission has the same pair at both ends. Collisions within a drive are negligible (32-bit random). Use time only as a sanity check (±30 s on phone UTC, `radio_rx_time` when set).
- Each log carries `sessions.uuid`, a device role (`mobile | base_logger`) and an install id, so files from two phones join without guessing.
- Export: the CSV v2 / zip format with the v8 columns, so the merge can be done on any machine.
- Note: in Network Mode the mobile transmits little (its own NodeInfo/position/telemetry, plus its traceroutes), so mobile→base samples will be sparse between traceroutes. Worth saying in the report UI.

## 4. Answers to the handoff's open questions

1. **Traceroute target and pacing: DECIDED 2026-10-22.** Target = strongest-SNR node heard directly (hops == 0) in the last **5 min**, not traced in the last **10 min**; fallback the map's base, then the 2nd/3rd strongest outside cooldown. Nothing eligible: back off, doubling the quiet window up to 5 min (don't stop). Quiet window 60 s on LONG_FAST scaled by preset airtime, 30 s floor, user-overridable. Hop limit **2**. Skip while the radio reports channel utilisation > 25%. Hard cap **30 traceroutes per hour**. *Changed 2026-11-26 (Meshtastic LLC's airtime request): hop limit **1**, at most **6 an hour** and never two within **5 min**.* No want_response NodeInfo broadcast probes (reply storm; firmware throttles them). *Superseded 2026-11-29: Surveys no longer trace a chosen node; they ask every node in direct range with one zero-hop broadcast trace route under the same limits (§6).*
2. **Density: DECIDED 2026-10-22 (windowed).** Each track point is credited with every paintable node heard within **±60 s and 250 m** of it (500 m until 2026-12-01); a **150 m** cell's density is the union of its track points' node sets, unioned across the map's sessions (continued drives deepen it). Hue stays measured: best paintable SNR at actual receptions, 50 m cells. Popover lists real receptions only. Legend: "Number = different nodes heard within ~250 m". Since 2026-12-01 each square shows its count, the layer is offered only on a map whose busiest square holds 3 or more nodes (`networkDensityMinNodes`), and it is not drawn while one node is picked (every square would say 1). The same window defines covered route % (D4), so map and summary agree.
3. **Parked-car pollution: DECIDED 2026-10-22 (mark stops, don't pause).** A stop = moved < **30 m in 3 min** (displacement, not GPS speed: a parked phone's speed jitters 0.5–2 m/s). Stop receptions count for hue, popover and raw data, and are excluded from density and nodes per mile; the map shows a small "stopped N min" marker. No "Include stops" toggle unless testers ask.

## 4a. Trace routes that went unanswered (investigation 2026-11-29)

Question: no automatic trace route from a Survey drive seemed to be answered. Is our request or our matching wrong? Compared line by line with firmware **v2.8.2.d5f1619** (the version `lib/proto/` is vendored from) and checked against the phone's database and `diag.log` (copied read-only on 2026-11-29). **Nothing was tested on a radio.**

**What the phone recorded.** Sessions 15–24 (2026-11-25 to 11-28, all Survey on the public Long Fast channel, the same mobile node `!f12c7261`) hold 14 automatic traces: **2 answered** (2026-11-25, hop limit 2 then; the targets heard us at −8 and −11.5 dB), **10 `MAX_RETRANSMIT`**, **2 `TIMEOUT`**. `diag.log` puts every `MAX_RETRANSMIT` 21 s after the send and both `TIMEOUT`s at the full 60 s. So traces have been answered; the claim "never" was wrong. (Base Mode "Trace route now" to our own base was answered twice too, sessions 8 and 11.)

**Our request matches the firmware.** `MeshtasticRadio.traceroute` sends `TRACEROUTE_APP` to the node with an empty `RouteDiscovery`, `want_response`, hop limit set, no `want_ack`, channel encryption: the same as the official apps.
- The firmware adds `want_ack` to every phone trace route to one node (`src/mesh/PhoneAPI.cpp:1905-1909`), so our node resends it; the target's answer stops the resends (`src/mesh/ReliableRouter.cpp:171-182`: a non-routing packet with our id in `request_id` counts as the receipt), and a relay heard repeating it is an implicit receipt (`ReliableRouter.cpp:58-88`). With neither, our own node NAKs it `MAX_RETRANSMIT` after 3 sends (`src/mesh/NextHopRouter.cpp:473-477`), ≈ 21 s on Long Fast, which matches the log.
- Trace routes are never PKI-encrypted or signed (`src/mesh/Router.cpp:1153`, `:1227`, `:700`), so the target only needs our channel. The answer comes back on the request's channel with hop limit `hopsUsed + 2` (`src/mesh/MeshModule.cpp:266-270`, `src/modules/RoutingModule.cpp:64-81`), `want_ack` copied. The target's `TraceRouteModule::allocReply` only ignores multi-hop *broadcast* requests (`src/modules/TraceRouteModule.cpp:486-494`).
- Matching: the answer is the packet from the target with our id in `request_id`; `route`/`snr_towards`/`snr_back` are read as the module writes them (`TraceRouteModule.cpp:133-150`, quarter-dB, `INT8_MIN` and `0xFFFFFFFF` unknown). Covered by `test/meshtastic/traceroute_test.dart`.
- Our node's Node Setup settings can't block it: `CLIENT_MUTE` and `rebroadcast_mode` only decide what it repeats (`src/mesh/FloodingRouter.cpp:164-167`; `RoutingModule.cpp:14-21` drops only undecodable packets under LOCAL_ONLY), and our trace sets its own hop limit. The Survey node was not on Node Setup's settings anyway: it handed the phone undecodable packets, which LOCAL_ONLY would not.
- The 60 s wait is ample: request and answer are about 1.5 s of Long Fast airtime together, and a relayed answer a few seconds more.

**Hardware data point (2026-11-29, the Meshtastic Python library, not the app):** from a T1000-E (firmware 2.7.26, public Long Fast, US) a trace to `!0aa2ae47`, heard directly at +8.75 dB, with exactly our request (`TRACEROUTE_APP`, `want_response`, hop limit 1, no `want_ack`, empty payload, channel 0) was answered in 2 s: hop_start 2 / hop_limit 2, route empty, 6.0 dB towards, 7.5 dB back, `request_id` = our id, which is the packet `_onTracerouteReply` takes. The same node failed twice from the app (sessions 19 and 20), both times 60 s after we last heard it and 750 m and 1.1 km further down the road. The request is not the cause.

**What the rows say instead.** `MAX_RETRANSMIT` means our node sent the trace 3 times and heard *no one* answer *or repeat it*, not even a relay (a repeat would have made it a `TIMEOUT`). And every trace went out exactly 60 s after the target was last heard: the planner traces when the mesh has been quiet for the quiet window, and quiet includes the target. In that minute the car had moved **320 to 1,600 m** (median ≈ 1.2 km, 9–25 m/s); the targets had been heard at −8 to −19 dB, except `!0aa2ae47` (+7.5 dB, 1.1 km back). The one trace sent standing still was answered. So the main reason is the design, not a bug: the trace asks a node we have just stopped hearing, from a car with a T1000-E, over a link that was already near the Long Fast limit. Those failures are true measurements ("couldn't reach X from here").

**Bugs found and fixed (commit on `claude/mt-trace-check`):**
1. **A target heard only on a channel we can't read** (session 23, `!3afa499e`: its only packet came in on channel hash 250). The firmware hands undecodable packets to the phone with the channel *hash* in `channel`; we counted it as direct and traced it on channel 0, which it can't read. Now only `NetReception.traceable` receptions make a target: decoded, `channelIndex` 0–7.
2. **A target with an unknown hop count** (session 24, `!98dcd20c`: `hop_start 0, hop_limit 2`). `_hopsOf` reads that as 0 hops; the firmware calls it unknown (`src/mesh/NodeDB.cpp:3696-3711`, `hop_start < hop_limit`). Not a target now. (Painting and node counts still treat it as direct; worth a separate look.)
3. **The trace always went out on channel 0.** It now goes on the channel the target was last heard on (`ProbeTarget.channel` → `NetworkTraceLink.traceroute(channel:)`).
4. **Our node's `MAX_RETRANSMIT` ended the trace at once** (≈ 21 s). It only means "no answer yet", so the app now keeps listening to the end of the 60 s wait and only then fails as `MAX_RETRANSMIT` (said as "your node sent the trace route 3 times").
5. **The phone's 30 s limit** (`PhoneAPI.cpp:1872-1878`) dropped a too-early trace with a client notification and no routing error, so we would have waited 60 s for a `TIMEOUT`. `traceroute` now refuses a second within 31 s as `RATE_LIMITED` without sending, and a `ClientNotification` answering a pending trace ends it at once (`RATE_LIMITED` / `REFUSED`). The guard is per `MeshtasticRadio`, so a zero-hop broadcast trace added beside it must use the same `_lastTracerouteAt`.

**Left open (for Andy):** the trigger. Options: trace a node heard within the last ~20 s, or heard within ~300 m of here, instead of the strongest of the last 5 min once it has gone quiet; or keep it as the "can it still hear me" probe it is now and say so in the summary. Hardware check: bench scenario `trace-route` (`tool/bench`, `docs/design/bench-rig/README.md`): one trace mobile → base on MeshTest, answered directly; then a deaf base, `MAX_RETRANSMIT` after the full wait. If that passes, the request path is proven and the field failures are RF and timing.

## 5. Out of scope (agreeing with handoff §8)

No Network-on-Base overlays, CarPlay, PAX counters, merged session type, painting of nodes known only from the node DB, or server upload.

## 6. Neighbor Info: which nodes hear which (2026-11-29, schema v18, **not tried on hardware**)

A Survey listens for Meshtastic Neighbor Info reports (NEIGHBORINFO_APP, port 71, protobuf `NeighborInfo`) that other nodes broadcast. Passive only: the app sends nothing for it, and asks no node for one.

**Firmware facts** (v2.8.2.d5f1619):
- `src/modules/NeighborInfoModule.cpp:129-138` (`runOnce`): a node broadcasts over LoRa only when `neighbor_info.transmit_over_lora` is on **and** it is off the default channel or the default frequency slot, and channel and air use allow it; otherwise it sends to `NODENUM_BROADCAST_NO_LORA` (its own phone only). So a public default mesh sends none over the air; private meshes may.
- `src/mesh/Default.h:35,38`: every 6 h by default, never more often than every 4 h. Expect them rarely.
- `NeighborInfoModule.cpp:62-80` (`collectNeighborInfo`): up to 10 neighbours (`MAX_NUM_NEIGHBORS`, `NeighborInfoModule.h:3`), each the node number and the SNR the reporter heard it at; `last_rx_time` and the neighbour's interval are left unset over the air, so the app reads neither. `last_sent_by_id` is left unset (relays forward the payload unchanged).
- `NeighborInfoModule.cpp:165-184`: a "dummy" report (one neighbour, node 0, SNR 0) is ignored; neighbours are the nodes whose transmissions the reporter heard (the last transmitter, `lastTransmitter` 191-212), i.e. heard directly.

**App:**
- Parse (`lib/data/radio/meshtastic/meshtastic_neighbor_info.dart`, `neighborReportFrom`, called from `receivedPacketFrom`): `ReceivedPacket.neighborReport` (`NeighborReport` / `ReportedNeighbor` in `radio_types.dart`). The reporter is the packet's sender; a report whose `node_id` is set and differs is dropped; neighbours 0, broadcast, the reporter itself and repeats are dropped; an empty report is none. Our own node's reports never reach it (the own-node filter).
- Store (`PacketProcessor._keepNeighborReport`): only while a Survey records (`networkSession`), relayed and replayed copies included (the SNRs are the reporter's, not the phone's), MQTT copies left out. Table `neighbor_reports` (session, time, reporter, neighbour, SNR), deleted with its session. The packet that carried the report is an ordinary `packet_events` row as before; the reported links are never a reception, sample, node count, density or export row.
- Read: `NeighborLinks` (`lib/services/network/neighbor_links.dart`, `neighborLinksProvider`): each reporter–neighbour pair once with its newest SNR.
- Show, only when some arrived: the node card ("Solar hears: Ridge (+6 dB), Valley (−3 dB)", "Heard by: …", under **Neighbor Info**); a relay known only by its last byte gets "Probably Solar: named in a Neighbor Info report" on the links card and "· probably Solar" on a node card's path row, when exactly one node named in the map's reports (our own nodes left out) ends in that byte. The paint rule (D2) is unchanged: this does not make such a relay paint. The written summary gets one optional sentence ("Solar reported which nodes it hears (2 nodes); its node card lists them.").
- MeshCore has nothing equivalent.

## 7. Asking nearby nodes (2026-11-29; replaces the automatic targeted trace)

**Not tried from the app on hardware**; the packets were checked once on air with the Meshtastic Python library (below). On a quiet mesh a Survey hears nothing, so it maps nothing; the automatic trace route of §4 Q1 only ever asked a node already heard. Since 2026-11-29 a Meshtastic Survey asks *everyone* in direct range instead, with one zero-hop trace route to the broadcast address, mirroring MeshCore's repeater discovery (`docs/design/meshcore.md` §11). "Trace route now" (Base Mode) is unchanged.

**What is sent** (`MeshtasticRadio.traceNearbyNodes`, capability `NearbyTrace`): one `TRACEROUTE_APP` packet, empty `RouteDiscovery`, `to` = `0xFFFFFFFF`, `hop_limit` 0, `want_response`, no `want_ack`, primary channel. Firmware v2.8.2.d5f1619:

- `src/mesh/PhoneAPI.cpp:1872-1883`: the phone may send a trace route at most once per 30 s, and to the broadcast address only with `hop_limit` 0 ("Multi-hop traceroute to broadcast address is not allowed", PR #6109). The app refuses to send while one of `traceroute()`'s requests waits, and Surveys never run "Trace route now", so the two don't share the 30 s.
- `src/mesh/Router.cpp:464-466`: `hop_limit` 0 from the phone is replaced with the configured default only when `want_ack` is set, so it stays 0; `Router.cpp:551-552` sets `hop_start` = `hop_limit` = 0. Hop scaling (`Router.cpp:530-546`) touches only position, telemetry, node info and neighbour info. `NextHopRouter.cpp:34` never relays `hop_limit` 0.
- `src/mesh/Router.cpp:1151-1153`: no PKI for a broadcast nor for `TRACEROUTE_APP`, so it goes out channel-encrypted; `Router.cpp:448-450` loops a broadcast back to our own node, which doesn't answer itself (`src/mesh/MeshModule.cpp:184`: no reply to our own non-addressed request).
- `src/modules/TraceRouteModule.cpp:486-508` (`allocReply`): a broadcast request is ignored only when it was relayed (`hop_limit < hop_start`); every node that hears ours directly answers. `TraceRouteModule.cpp:133-146`: the request isn't addressed to it, so it appends both its node number to `route` and the SNR it heard us at to `snr_towards`.
- `src/mesh/MeshModule.cpp:263-273` (`setReplyTo`) with `src/modules/RoutingModule.cpp:64-81`: the answer goes to us on the request's channel with `hop_limit` 0 because our `hop_start` was 0 (for a 2.5+ node, whose packets carry the bitfield that makes `hop_start` 0 valid, `NodeDB.cpp:3675-3691`, `getHopsAway` `NodeDB.cpp:3696-3710`). That `mp.hop_start == 0` rule only exists since **2.7.19** (commit f710cd6, PR #9455, 2026-01-28): an older node answers with its full hop limit, so relays may pass copies of its answer on. **On meshes with pre-2.7.19 nodes the answers can cost relay airtime.** The app keeps the first copy of an answer (same sender and packet id) and drops later ones, so a relayed copy is never a second reception.

**On air, 2026-11-29** (lead, Meshtastic Python library on a T1000-E, firmware 2.7.26, public Long Fast, US; the app's code was not running): one zero-hop broadcast trace (to `0xFFFFFFFF`, `hop_limit` 0, `want_response`, no `want_ack`).
1. Our own node at once handed the phone a local `ROUTING_APP` packet from itself to itself, `request_id` = the trace's id, `error_reason` NO_RESPONSE, before any answer. The app ignores it for the ask (nothing listens for NAKs to that id; answers are taken for the whole 2 min window).
2. `!0aa2ae47` (Seeed solar node, older firmware) answered: `TRACEROUTE_APP` to us, `request_id` = our id, `hop_start` 3, `hop_limit` 3 (heard directly), rx SNR 7.75, RSSI −67, `route` = [our node, `!0aa2ae47`], `snr_towards` = [0, 23], `snr_back` = [31]. Our own node is listed first with a placeholder SNR 0, so the answerer's "heard us" SNR is the **last** entry of `snr_towards` (23 / 4 = 5.75 dB).
3. It answered with hop limit 3, not 0 (pre-2.7.19, above).
4. For comparison, a one-hop unicast trace (hop limit 1) to the same node was answered in 2 s: `hop_start` 2, `hop_limit` 2, `route` empty, `snr_towards` = [24], `snr_back` = [30]. The only other direct neighbour (−12 dB) did not answer the broadcast.
These packets are the fixtures of `test/meshtastic/nearby_trace_test.dart`.

**How answers are recorded.** The radio remembers each request id for 2 min. A `TRACEROUTE_APP` packet carrying one of those request ids and heard directly (hops 0) comes out of `receivedPacketFrom(answersNearbyTrace: true)` as a `discover` packet from the answering node: rx SNR/RSSI = how we heard it, `uplinkSnr` = the **last** `snr_towards` entry (`nearbyTraceUplinkSnr`: `route` empty, [answerer] or [our node, answerer], one SNR per listed hop; INT8_MIN = unknown; any other node in the route = a relayed path, no uplink). A second copy of the same answer (same sender and packet id) is dropped. `PacketProcessor` stores it once as a passive row (`uplink_snr` filled), emits it as a reception, and `NetworkPaintable` paints it like any direct packet. The trace route completer (`_onTracerouteReply`) ignores it (no pending trace with that id), so nothing is double-recorded, and a "Trace route now" answer is unchanged (`other`, no uplink). A relayed answer is an ordinary relayed row. Nothing is written by the runner; no `traceroute` rows come from Surveys any more (old drives' rows still show in the stats).

**When** (`RepeaterDiscoveryPlanner.meshtastic`, run every 5 s by `NetworkTraceRunner`): no node heard directly (0 hops, not our own) for the quiet window (60 s on Long Fast scaled by airtime, never under 30 s, the user's override), at least 5 min since the last request (`NetworkProbePlanner.minTraceGap`), at most 6 in any hour (`maxTracesPerHour`, the 2026-11-26 limits agreed after Meshtastic LLC's airtime request), and at least 250 m from where the last one was sent; none without a GPS fix or while the radio reports more than 25 % channel use (a report older than 5 min is ignored). Send times are kept in `network_ask_sent_meshtastic` so a restart mid-drive keeps the gap and the cap. Same setting as before, `network_auto_trace` (on by default), now worded "Ask nearby nodes when it goes quiet"; main node and a Meshtastic second node; never in Base Mode or demo mode.

**Airtime.** The request count is at most what the targeted traces could send (6 an hour, 5 min apart), and the request is never repeated. Each node in direct range adds one answer, so a request heard by several nodes costs more than one targeted trace did; it only goes out when no node has been heard directly for the quiet window, which on a working mesh is rare. To check on hardware from the app: how many answers collide when several nodes answer at once, why one direct neighbour didn't answer (too weak at −12 dB, or its firmware), and how often pre-2.7.19 answers get relayed.
