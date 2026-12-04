# Front panel design kit

The UI takes its cues from a two-way radio's **front panel** (most of it)
and its **operating manual** (checklists and notes). The standing direction
stays: orange highlights, a light 1980s hardware/arcade touch (never a
costume), cyan as the display colour, mono readouts in B612 Mono.

Kit: `lib/ui/panel/` (import `package:mesh_analyzer/ui/panel/panel.dart`).
Gallery of every widget: `lib/ui/panel/panel_gallery.dart`. To see it as
PNGs (phone, iPad, 320 px; dark and light; text 1.0 and 1.3):

    PANEL_RENDER_DIR=/some/dir flutter test test/panel/panel_gallery_test.dart

The approved reference mockup is two panels: a mode panel (LCD, MODE, F1/F2
keys, a dashed F3 key) and a pre-drive procedure (numbered steps, NOTE, a
big REC key). The gallery recreates both and adds a recording panel and a
setup panel.

## Widgets: when to use each

| Widget | Use it for |
|---|---|
| `PanelSurface` | The frame around one group of controls (a card, a sheet's body, a setup step). Header strip = what this panel is (left) and where you are (right): `SURVEY` / `PROCEDURE 1 · PRE-DRIVE`. Optional one-line silkscreen `footer`. Screws on by default; turn them off for small or nested panels. Never nest a `PanelSurface` in another. |
| `panelGutter` (22) | Horizontal inset for content inside a panel. `ProcedureList` applies it itself; wrap the rest in `EdgeInsets.symmetric(horizontal: panelGutter)`. |
| `LcdReadout` | The one place live numbers are "displayed": frequency, a margin, a node and channel. `big` + `bigUnit` for the headline figure, `LcdLine(label, value)` for small lines, `lamps` on the right, `child` for a meter. At most one LCD per screen area; don't use it for static text. |
| `SMeter` / `SMeter.margin` | A signal meter, inside an `LcdReadout.child`. Use `SMeter.margin(marginDb:)` for anything measured (it uses `MarginBand` edges and the `SignalColorMapper` ramp); `SMeter(value:)` only for a plain 0..1 level. |
| `Silkscreen` | A printed section label with a hairline ("MODE", "SESSION"). Replaces `SectionLabel` inside panels. |
| `PanelKey` + `PanelKeyRow` | A choice between modes or functions. The LED shows which is on; never add a checkmark. Each key: legend (`F1`), a title of one or two words, and **one plain sentence** that carries the meaning. Put keys in a `PanelKeyRow` (equal heights, stacks on narrow/large text). Null `onPressed` = disabled (dimmed). |
| `PanelKeySecondary` | A dashed key for an extra function or a way into a Pro feature (`tag: 'Pro'`). One line, no description. |
| `PanelTag` | Small boxed tag: `PRO`, `FREE`, `NEW`. |
| `Lamp` | A status LED with a label (BLE, GPS, REC, BASE HEARD). In an `LcdReadout` it draws as a display dot automatically. Give `semanticValue` ("connected") when on/off isn't enough. |
| `ProcedureList` / `ProcedureStep` | Any checklist the user must pass before acting (pre-drive, Node Setup, preflight). Status word + kind: `ok` (cyan), `fix` (orange, needs the user), `wait` (muted), `info` (neutral). A step that needs fixing gets a `PanelButton` as `action`. |
| `PanelButton` | Small outlined inline fix ("SWITCH TO PUBLIC MESH"). Only inside a step or a note. |
| `PanelNote` | Manual-style NOTE (context), CAUTION (could go wrong), WARNING (data or node settings at risk). One or two sentences. |
| `RecKey` | The one primary action of a screen, at the bottom of its panel. `rec` (orange, record dot) to start recording, `neutral` for a primary action that isn't recording (Apply), `danger` (stop square) for Stop / End. One `rec` or `danger` key per screen. |
| `ReadoutTile` | A stats grid cell: label, value, unit, optional bar. `lcd: true` for live values, plain for totals. |
| `UnbrokenText` | Caps text that must never break inside a word; used by keys and steps, available for others. |
| `PanelColors` | The only colours the kit uses (`PanelColors.of(context)`), registered for both themes in `app_theme.dart`. Use these tokens in new panel code; don't hard-code colours. |
| `PanelText` | Text styles: `silkscreen`, `legend`, `value`, `body`, and `forNumber` (switches a value with a decimal point to B612, because B612 Mono gives the point a full cell: "4. 1"). |

## Fonts: what stays in the normal font

- **Mono caps (B612 Mono):** labels, key titles, step labels, status
  words, tags, header strips, values and units. Keep them short: a few
  words.
- **Normal UI font (B612, sentence case):** every sentence. Key
  descriptions, step subtitles, notes, error explanations, anything a
  person reads as prose. Long all-caps text is hard to read; never
  upper-case a sentence.
- Numbers with a decimal point: `PanelText.forNumber` (B612).
- Never a seven-segment or "digital" font.

## Spacing

- Panel content inset `panelGutter` (22 px); between panels 20 px on a phone,
  24 px on iPad.
- Silkscreen label → its content: 10 px. Between sections in a panel:
  14 to 18 px. Between procedure steps: 12 px (built in).
- Keys: 12 px apart. Tap targets are at least 48 px (built in).
- Everything lays out from 320 px wide to iPad and at text scale 1.3; the
  gallery test checks it. Use `PanelKeyRow` rather than a bare `Row` of keys.

## Themes

Both are real designs: **Night** is a charcoal panel with a backlit cyan
LCD; **Bright** (sunlight) is a pale warm-grey panel, near-black silkscreen,
a reflective dark-on-pale LCD and burnt-orange text. The Appearance setting
(Automatic / Bright / Night) picks the theme; panels follow it with no
extra code. Check both in the gallery PNGs after any change.

## Do and don't

- Do give each screen one panel identity: the header says what it is.
- Do let the plain sentence under a key carry the meaning; the title is a name.
- Do keep orange for the one thing to act on (selected key, FIX, REC).
- Don't imitate any real radio maker's look, logo, model names or layout;
  this is a generic instrument. No made-up model numbers either.
- Don't use the word "Meshtastic" as branding (factual compatibility text
  only, as elsewhere).
- Don't stack LCDs, or put every number in an LCD: totals go in `ReadoutTile`s.
- Don't overdo the retro: no scanlines, fake glass glare, bevel stacks,
  CRT glow or pixel fonts.
- Don't mix Material cards/chips into a panel; use the kit's widgets.

## Wording

The two session modes have new names:

| Code (unchanged) | Old UI name | New UI name | Plain sentence under the key |
|---|---|---|---|
| `sessions.mode = 'network'`, `startNetworkSession`, `NetworkStartForm`… | Network Mode, "drive" | **Survey** | Map a mesh. Drive and log every node you hear. |
| `sessions.mode = 'base'`, `startSession`… | Base Mode | **Link test** | Test your own link. Base and mobile, private channel. |

- Survey: one node, listens to a mesh (any channel, public included), maps
  which nodes you hear where. A single recording is still "a drive" where
  that word fits ("START DRIVE").
- Link test: your own base and mobile node on the private MeshTest channel,
  pings, range.
- Node vs radio rules (CLAUDE.md) still apply: "node" for the device,
  "radio" for its LoRa radio and settings.
- **Never change** code identifiers, pref keys, ValueKeys, database values,
  print logs or file formats when renaming on screen. Only user-facing text.
