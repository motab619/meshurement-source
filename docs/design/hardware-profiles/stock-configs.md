# Stock hardware configurations for common nodes

Researched 2026-11-16 (web only, nothing measured by us). For each node as it
ships: the stock LoRa antenna, any coax between the board and the antenna, and a
suggested hardware profile entry. Figures are for 915 MHz unless marked.

Labels: **V** vendor-stated · **V-meas** measured by the vendor or its antenna
supplier · **FCC** from an FCC filing · **M** independently measured ·
**est** our estimate · **snippet** seen only in a search result (page blocked).

## Suggested profile entries

| Node | Antenna gain | Cable | Length | Connectors | Net (approx.) | Confidence |
|---|---|---|---|---|---|---|
| Seeed T1000-E | 0.4 dBi (FCC, snippet); vendor says ≥ 1.3 | none | 0 | 0 | +0.4 dBi | medium |
| Seeed Solar Node P1 / P1-Pro | 2.0 dBi (V) | micro-coax pigtail (assumed) | 0.06 m | 2 | +1.7 dBi | gain medium-high, cable low |
| … with the 300 mm kit cable in the path | 2.0 dBi | add RG-174 class | +0.3 m | +1 | +1.3 dBi | low |
| Seeed Wio Tracker L1 (bare board) | 2 dBi (placeholder, not published) | micro-coax | 0.06 m (V) | 2 | +1.7 dBi | gain low, cable high |
| Seeed Wio Tracker L1 Pro | 3.0 dBi (V) | micro-coax (assumed internal) | 0.06 m (assumed) | 2 | +2.7 dBi | gain medium, cable low |
| Heltec V3 (boxed spring antenna) | 2.0 dBi at 915, 1.9 at 868 (V-meas peak) | part of the antenna | 0.03 m | 1 | +1.9 dBi | medium-low |
| Heltec T114 (bare) | 2.0 dBi (same spring antenna, inferred) | part of the antenna | 0.03 m | 1 | +1.9 dBi | low |
| Heltec T114 with shell kit | 0 dBi at 915, −1.5 at 868 (V-meas, antenna identity inferred) | micro-coax | 0.1 m (assumed) | 2 | −0.4 dBi | low |
| Muzi Works H1, stubby | 0 dBi (not published) | micro-coax | 0.10 m (V) | 2 | −0.4 dBi | low |
| Muzi Works H1, 17 cm whip | 2.15 dBi (nominal half-wave; Muzi publishes no gain) | micro-coax | 0.10 m (V) | 2 | +1.8 dBi | gain low, cable medium |
| RAK4631 starter kit, rubber antenna | 2.0 dBi (V label; datasheet peak 3.4) | micro-coax (assumed) | 0.1 m | 2 | +1.6 dBi | gain medium, cable low |
| RAK4631 starter kit, PCB antenna | 0 dBi (V peak 0.8, 42 % efficient) | built-in lead | 0.1 m | 1 | −0.3 dBi | medium |
| LILYGO T-Echo | −1 dBi at 915, 0 at 868 (est from measured mismatch) | micro-coax (assumed) | 0.05 m | 2 | −1.3 dBi | low |
| LILYGO T-Beam v1.1 / v1.2 | −1 dBi (est: ~2 nominal minus ~3 dB mismatch) | none (SMA on board) or 0.1 m micro-coax (U.FL boards) | 0 / 0.1 m | 1 / 2 | −1.1 / −1.4 dBi | low |
| LILYGO T-Beam Supreme | 0 dBi (V-meas −0.09; nameplate 2) | none | 0 | 1 | −0.1 dBi | medium |

Loss arithmetic: 1.13 mm micro-coax ≈ 1.5–2 dB/m, RG-174 ≈ 0.95 dB/m, RG-316 ≈
0.85 dB/m at 915 MHz; 0.1 dB per connector. **The app's cable list
(`lib/services/rig_math.dart`) has no micro-coax entry**; most of these nodes
use it. Add `1.13 mm micro-coax (U.FL pigtail)` at about 1.8 dB/m before these
become presets.

## What the figures rest on

### Seeed SenseCAP Card Tracker T1000-E
- Internal antenna, no coax (V). LR1110.
- FCC 15.247 report: PCB antenna, 0.39 dBi (snippet; exhibit not opened). Seeed's April 2026 blog: FPC, ≥ 1.3 dBi, efficiency ≥ 28 % (snippet). The two disagree.
- FCC grant Z4T-T1000-E: conducted power 0.12 W (20.8 dBm); firmware asks for 22 dBm.
- No independent measurement found.

### Seeed SenseCAP Solar Node P1 / P1-Pro
- Rod-shaped rubber antenna, 868–915 MHz, 2 dBi (V, Seeed wiki); about 70 mm. RP-SMA on the case. Wio-SX1262, 22 dBm.
- Kit cable: retailers list "RP-SMA male to SMA female, 300 mm"; CNX Software says RP-SMA both ends. Cable type not published. Whether the stock antenna needs the cable or screws straight on is not documented: check on Andy's unit.
- Internal pigtail (module I-PEX to the case connector): not documented; assumed like the L1's 60 mm lead.
- P1 and P1-Pro share the radio and antenna.

### Seeed Wio Tracker L1 / L1 Pro
- L1 (bare board): loose antenna, gain not published; "60 mm RF cable (RP-SMA female to IPEX)" in the part list (V).
- L1 Pro (cased, 2000 mAh): "LoRa antenna for L1 Pro: 3 dBi" (V, Seeed wiki). Sources disagree on whether the case has RP-SMA or the antenna goes to I-PEX; an internal pigtail is likely.
- Wio-SX1262, 22 dBm. The firmware's "L1 Pro 1W" variant is different hardware.
- No independent measurement found.

### Heltec WiFi LoRa 32 V3
- Boxed antenna matched (by photo, medium confidence) to Heltec/VAE "868/915 spring antenna": 43 mm spring on 30 mm of 1.13 mm coax to a U.FL plug.
- Supplier chamber figures: 1.91 dBi and 51.5 % at 868; about 2.2 dBi and 46.4 % at 915; VSWR ≤ 1.9 over 860–920 (V-meas).
- One forum NanoVNA reading of a new V3's antenna: VSWR 5.62 (M, single unit, snippet). Antenna sellers quote "SWR 3.5" for stock stubbies without a measurement. If the field reports are right, the real figure is nearer −1 dBi.
- SX1262, 21 ± 1 dBm.

### Heltec Mesh Node T114
- Bare: "LoRa antenna x1" on U.FL; an owner describes an internal coil antenna, probably the same spring (inferred).
- Shell kit: U.FL to right-angle SMA pigtail plus an 868/915 antenna. A Heltec/VAE rubber rod sheet (60 mm, SMA) gives −1.56 dBi / 29 % at 868 and about +0.1 dBi / 37.5 % at 915; not confirmed to be the T114's.
- SX1262, 21 ± 1 dBm. FCC ID 2A2GJ-HT-N5262 exists; exhibits not opened.

### Muzi Works H1 (cased Heltec V3)
- Sold with a universal 868/915 stubby, or with Muzi's 17 cm whip.
- Whip: SWR 1.3 (V), buyers' NanoVNA readings about 1.15–1.3 at 915 (M, reviews). Gain not published.
- Case design calls for a 10 cm U.FL to SMA pigtail (V); cable type not stated.

### RAK WisBlock starter kit (RAK19007 + RAK4631)
- Ships with a rubber antenna on an IPEX to RP-SMA pigtail and a LoRa PCB antenna.
- Rubber antenna (Sunnyway SWE047-ZT): sold as 2 dBi; datasheet peak 3.4 dBi at 915, 2.5 at 868, efficiency about 72 %, VSWR 1.7 (V).
- PCB antenna (RAKARB03/04): peak 0.7–0.8 dBi, efficiency about 42 %, 100 mm lead (V).
- RAK4630 module was FCC-certified with a 3.0 dBi rod antenna. SX1262, 22 dBm.
- Kit pigtail length not published (RAK's separate part is 65 mm). No independent measurement found.

### LILYGO T-Echo
- 60 mm stubby; no gain published. U.FL on the board, short internal lead.
- Antenna alone at 915: VSWR 3.68 (M, Meshtastic antenna-reports, verdict "No"). LILYGO's own readings: 4.2 alone at 868, but 2.75 at 915 and about 1.2–1.6 at 868 mounted on the device (V-meas). A review reports about 6; the 7.87 figure could not be verified.
- SX1262, up to 22 dBm.

### LILYGO T-Beam
- v1.1 / v1.2: 180 mm hinged whip labelled 915/923 MHz; no gain published. Antenna alone: VSWR 6.3 at 915, flat 5–7 from 800 MHz to 1 GHz (M, antenna-reports, verdict "No"); about 3.2 dB mismatch loss. SMA on older boards, U.FL plus adapter on v1.2 / SX1262 boards. SX1276 20 dBm or SX1262 22 dBm.
- Supreme: 88 mm "2 dB" antenna; the supplier's own sheet measures −0.09 dBi peak, 38 % efficiency, VSWR 1.38 at 915; 1.75 on the board (V-meas). SMA on the board edge (Meshtastic docs say U.FL: conflict).

## Caveats

- Vendor gains are peak figures; small antennas at 30–50 % efficiency average 3–5 dB below their peak.
- Antenna-alone VSWR readings overstate mismatch for antennas designed to work against the device's ground (LILYGO shows this for the T-Echo).
- FCC mirrors (fcc.report, fccid.io) block automated fetches, so no FCC antenna exhibit was read directly. Worth opening by hand: Z4T-T1000-E, Z4T-WIO-SX1262, 2A2GJ-HT-N5262.
- Nothing here distinguishes hardware revisions beyond what is stated.

## Sources

Seeed
- https://wiki.seeedstudio.com/t1000_e_intro/
- https://files.seeedstudio.com/Seeed_Certificate/documents_certificate/114993591-FCC.pdf
- https://fccid.io/Z4T-T1000-E
- https://www.seeedstudio.com/blog/2026/04/22/meshtastic-antenna-upgrade-fiberglass-vs-rubber-duck/
- https://wiki.seeedstudio.com/meshtastic_solar_node/
- https://meshtastic.org/docs/hardware/devices/seeed-studio/sensecap/solar-node/
- https://www.cnx-software.com/2025/04/24/sensecap-solar-node-p1-and-p1-pro-are-low-cost-outdoor-meshtastic-repeaters/
- https://www.robotshop.com/products/sensecap-solar-node-p1-pro-for-meshtastic-w-gps-battery
- https://nodakmesh.org/blog/seeed-meshcore-starter-kit-guide
- https://wiki.seeedstudio.com/wio_tracker_l1_node/
- https://wiki.seeedstudio.com/lora_antenna_selection_guide/
- https://meshtastic.org/docs/hardware/devices/seeed-studio/wio-series/tracker-l1/
- https://store.comet.bg/download-file.php?id=30876 (L1 Lite datasheet), ?id=32899 (L1 Pro)

Heltec, Muzi Works
- https://heltec.org/project/wifi-lora-32-v3/
- https://resource.heltec.cn/download/Antenna/868_915spring.pptx
- https://resource.heltec.cn/download/Antenna/vae-rubber/868-915_2026-1-22(1).pdf
- https://heltec.org/project/mesh-node-t114/
- https://ndoo.sg/projects:amateur_radio:meshtastic:retail_devices:heltec_t114
- https://meshtastic.discourse.group/t/heltec-range-testing/11721
- https://muzi.works/products/h1-complete-device-heltec-v3-running-meshtastic
- https://www.muzi.works/products/whip-antenna-17cm
- https://www.printables.com/model/741974-h1-case-for-heltec-v3-running-meshtastic

RAK, LILYGO
- https://docs.rakwireless.com/product-categories/meshtastic/wismesh-starter-kit/quickstart
- https://downloads.rakwireless.com/Accessories/Antenna/Rubber-Antenna/2701C042_Sunnyway_LoRa%20Antenna_SWE047-ZT_20240411.pdf
- https://downloads.rakwireless.com/LoRa/WisBlock/Accessories/RAK_PCB_Antenna_for_LoRa_863-870_MHz_(RAKARB04)_Datasheet.pdf
- https://docs.rakwireless.com/product-categories/wisblock/rak4631/datasheet/
- https://forum.rakwireless.com/t/rak4631-fcc-antenna-options/13586
- https://github.com/meshtastic/antenna-reports (Stock_T-Echo.pdf, Stock_T-Beam.pdf)
- https://github.com/Xinyuan-LilyGO/T-Echo
- https://hamradiotherapy.com/mesh/lilygo-t-echo-review/
- https://meshtastic.org/docs/hardware/devices/lilygo/tbeam/
- https://github.com/Xinyuan-LilyGO/LilyGo-LoRa-Series/blob/master/docs/datasheet/T-BEAM-S3-LORA-2DB-ANT.pdf
- https://github.com/Xinyuan-LilyGO/LilyGo-LoRa-Series/blob/master/docs/en/t_beam_supreme/t_beam_supreme_hw.md
