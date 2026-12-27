# WoodlandXmas

A winter-forest watch face for the **Garmin Venu Sq 2** (320 × 360), and the record of how it was made: from a
single generated panel of artwork to a signed release that reads the watch's own sensors.

Every step below left the number that justifies the next one, and each measurement is quoted so it can be
re-checked rather than taken on trust.

---

## 1. Concept: a panel, not a spec

The starting point was one flat image — a "wood and pine-leaf Christmas" panel, 320 × 360, generated as a
design target. It is the SPEC: its palette, its row positions and its ornament are the contract, and every
later number is measured from it rather than invented.

![The concept panel](docs/images/01-concept_reference.png)

Reading it gave the palette (`#ECD39F` ink mean, a muted `#78432D` for the holly red, the plate's brown
family), the row bands (date 56–79, clock 100–143, values 244–261, and so on), and the problem that shaped the
whole project: **the model drew every value at 20–24 px, under the 26 px floor** a reading needs to be legible
at arm's length. So the panel could supply the look, but not the sizes.

`docs/SPEC.md` is where that reading lives — including the twelve readouts and the size each must be re-set to.

## 2. Splitting the drawing into layers

A face cannot use a still: the values change, so the artwork had to become parts. The panel was cut into
`plate`, `chrome`, `icons`, `accents` and `text`, and each part was checked against the panel it came from.

![The design panel against the assembled face](docs/images/02-layers_vs_face.png)

*The design panel (left, blue outline) against the assembled face (right): every derived layer was checked against the drawing it came from before the next one was added.*

The rule that came out of this step: **a layer is not a position**. Deriving a layer tells you what a part
looks like, never where it goes — placement is a number in `XLayout.mc`, measured on a 1:1 capture. And text
lifted out of the artwork is *reference*, never an asset: it gives the font, weight, tracking and the position
each value occupies, while the shipped glyphs are rendered fresh from that font (next step).

## 3. Type from the artwork, not from a font file

The face does not use a `.fnt` atlas. An atlas is alpha-only, so it cannot carry the ink's metal treatment —
the bevel, the outline, the drop shadow that make the numbers look stamped into the wood. Every reading is
therefore a **per-glyph bitmap**, rendered from the design's own type face at the exact ink height it must ship
at.

![The four type treatments](docs/images/03-type_bevel.png)

*The treatment proved in four steps: (A) flat ink such as `drawText` gives, (B) gradient, (C) gradient with a 1 px bevel, (D) bevel plus a soft shadow — D is what ships.*

`gen/make_xmas_glyphs.py` builds five atlases (time 66 px, value 26, small 21, unit 13, battery 17) and writes
the metric tables the view consumes. The treatment is measured, not tuned by eye: the bevel width, the emboss
polarity and the shadow offset were each proved against the artwork before being adopted.

## 4. Assembly

The plate, chrome, capsules, rail and glyph atlases assemble into the face, and two structural rules decide
whether that render is legible:

1. **Place every run by its baseline** — `y = BOTTOM − INK(atlas)` — with the bottoms taken from the design's
   own per-element boxes. Re-sizing an atlas then moves the ink *up* and leaves the bottom where the design put
   it; placing by ink top lets the ink grow downward out of its row.
2. **A gauge that moves is drawn, not pre-rendered.** Pre-rendered levels can only show a marker where the
   artist put it; one rail plus a marker computed from the reading can show any value.

## 5. Placing by baseline, and the trap inside the measurement

The fix for the units was structural: **place by baseline** — `y = BOTTOM − INK(atlas)` — with the bottoms
taken from the design's own per-element boxes. Re-sizing an atlas then moves the ink *up* and leaves the
bottom where the design put it.

Measuring those boxes surfaced a trap worth writing down:

| element | design box | baseline used |
|---|---|---|
| battery `80%` | 34–50 | 50 |
| date | 58–81 | 81 |
| clock | 100–167 | 167 |
| HR digits | 193–220 | 220 |
| `bpm` | 204–224 | 224 |
| steps `45,678` | 243–268 | **264** |
| distance `99.9` + `km` | 243–264 | 264 |
| temperature | 280–300 | 300 |
| sunrise / sunset | 305–325 | 325 |

**A bottom measured with a descender is not a baseline.** The comma in `45,678` reaches 268 while the digits
it sits under end at 264 — aligning every row to the raw band bottom lifted the numbers 4 px. The gate that
now enforces this, `gen/row_bottoms.py`, compares all twelve runs against that table on a 1:1 capture and fails
past 2 px.

## 6. The body battery became a rail and a circle

The eleven-level arc was replaced with one rail plus a drawn marker:

![The rail and its circle](docs/images/05-battery_rail.png)

- The artwork's own marker was lifted out of the rail by mirroring the rail's columns over the hole, so the
  outline and mid line survive intact.
- The mid line was fitted as a circle — **centre (81.4, 158.7), R 149.9, −121.7° to −57.8°, residual mean
  0.98 px** — and the view paints a filled circle on that path at the battery's fraction.
- The rail is drawn **10 % smaller** than the artwork's box (148 × 34 against 164 × 38), scaled about its
  centre so it stays where it sat.
- The mid line **attenuates at the circle**: lit up to the reading, dim after it. The artwork had that boundary
  frozen where its marker was drawn, which read as a colour step in an otherwise empty rail.

Two rendering traps this step makes concrete:

- **`dc.setColor` takes `0xRRGGBB`, not an RGB565 word.** A colour sampled as `(206,176,125)` and packed to
  565 draws teal-green. Emit sampled colours as `0x%02X%02X%02X`.
- **Seed a path pen at the path's START angle, not at 0°.** 0° is the fitted circle's rightmost point, far off
  the rail, so the first `drawLine` runs as one straight chord across the whole face.

## 7. Extremes, because the fixture is the easy case

A layout that is right at one set of values can still break at 0 or at 199 bpm. `tools/sweep_values.py` renders
the minimum, middle and maximum of every reading and assembles the sheet:

![Minimum, middle and maximum](docs/images/06-extremes.png)

- **MIN** — `Mon 1`, `00:00`, 42 bpm, 0 steps, 0.0 km, −9.9 °C, 0 %: marker at the rail's left end, capsules
  unlit, no envelope.
- **MID** — `Wed 15`, `12:34`, 120 bpm, 12,345, 12.3 km, 21.0 °C, 55 %.
- **MAX** — `Sun 31`, `23:59`, 199 bpm, 98,765, 99.9 km, 45.9 °C, 100 %: marker at the right end, all capsules
  lit.

All twelve runs sit within 2 px of their design baselines at all three extremes.

## 8. Reading the watch, not a fixture

Up to this point the face drew development constants, so a release would have shown `12:34` on a wrist forever.
The readings now come from `XData.read()` — clock and date from `System`, heart rate from `Activity`, steps,
distance and stress from `ActivityMonitor`, the zone from `UserProfile.getHeartRateZones`, battery from
`getSystemStats`, temperature in tenths with statute conversion, sunrise and sunset from `Weather` with a NOAA
fallback, and the mail mark from the notification complication. They are cached per minute, so a per-second
redraw does not re-read the sensors.

![The release build reading the simulator](docs/images/07-real_data.png)

That render is the release build in the simulator: `07:02`, `Sat 12`, 0 bpm, 0 steps, 0.0 km, 8.0 °C, 50 % —
the zeros are the simulator having no sensors. Sunrise and sunset are blank here for the same reason: no
location, no sun times. On the watch they fill from the phone's position.

## 9. Every region, not one

The face is built for a worldwide wrist, and each rule below is the contract it keeps:

- **A reading's unit travels with its value.** `temperatureUnits` and `distanceUnits` choose the unit at the
  data path (`°F`, `mi`) and the label is drawn from the same dictionary entry — a converted value with a fixed
  label reads `69.8 °C` on a statute wrist. The divisors are 100 000 cm to a kilometre and 160 934 to a mile,
  taken in integer centimetres; `mi` (20 px) is narrower than `km` (26), so the row cannot overflow.
- **One clock rule for every row that shows a time.** `hhmm(h, m, is24)` serves the clock *and* the sun row:
  24-hour is zero-padded, 12-hour is not (`3:05`) and carries `am`/`pm` beside it in the 21 px atlas. The
  clock is centred on the design's ink box (x 45..273, centre 159), so the shorter 12-hour string keeps the
  face's axis.

- **Weekday names for the 25 Latin-script languages the watch lists** (`XDays`), chosen from
  `systemLanguage`, stored as one `|`-joined string per language and split once. The date is
  `<weekday> <day>`, which carries no month and therefore no day/month order to misread — and this SDK exposes
  no region to get that order right with.
- **The atlas is generated to the languages.** The generator refuses a table whose characters the atlas cannot
  draw and de-duplicates every charset, so coverage is a build-time property rather than a review habit. A
  missing glyph is not an error at runtime: the drawer advances 6 px and paints nothing.

Everything above is proven by fixtures — `min`, `mid`, `max`, a 12-hour statute `us`, `uswide` — and a
language sweep that captures all 25 date rows:

```
python tools/sweep_values.py --profiles min mid max us uswide
python tools/sweep_languages.py
```

## 10. The face

![The face](docs/images/08-final.png)

## 11. The same face in four seasons

The plate is the only thing that changes. Each season is a reference-conditioned re-dress of
`docs/layers/plate_1x.png` (`python tools/nb3_seasons.py`), and the returned render is masked with the shipped
plate's own alpha, so the silhouette - the carved border, the rounded corners, the recessed field shapes - is
byte-identical to the one `XLayout`'s twelve baselines were measured against. Nothing about the layout moves:
the rows land within 1 px of the shipped face at the top, and the measured ink/plate contrast at the weakest
row (the date, cream on wood) moves from 2.6:1 in summer to 2.4:1 in winter.

<table>
<tr>
<td align="center"><img src="docs/images/09-season_summer.png" width="240"><br><b>Summer</b><br>the shipped plate</td>
<td align="center"><img src="docs/images/09-season_spring.png" width="240"><br><b>Spring</b><br>blossom, fern, moss</td>
</tr>
<tr>
<td align="center"><img src="docs/images/09-season_autumn.png" width="240"><br><b>Autumn</b><br>turning leaves, acorns</td>
<td align="center"><img src="docs/images/09-season_winter.png" width="240"><br><b>Snowy winter</b><br>settled snow, frost</td>
</tr>
</table>

To ship a season: copy `docs/plates/<season>_320x360.png` over `ciq/resources/drawables/xmas_plate.png` and
rebuild. The plates are 1x RGBA, the size Connect IQ draws at; the 2K masters stay in the gitignored
`out/seasons/`.

**Switching is automatic.** `XSeason.forMonth` maps the date to a season (Mar–May spring, Jun–Aug summer,
Sep–Nov autumn, Dec–Feb winter) and flips it six months when the watch reports a position south of the
equator, so a December wrist in Sydney wears summer. A face gets no hemisphere from the device, so
`Position.getInfo()` is the only source and a missing fix is treated as northern.

All four plates are packed into the binary (+350 KB of `.prg`) but only today's is loaded. Measured on the
simulator: **80,176 B used of 126,880 with one plate resident, 82,440 B with all four held at once** — 2.3 KB
apart, so the plate is not what the memory budget has to worry about.

### Dated plates

Three more plates belong to a date rather than a season, and a dated plate always beats the seasonal one:

| date | plate |
|---|---|
| 24–26 December | Christmas week |
| 31 December, 1 January | New Year |
| Good Friday → Easter Monday | Easter |

Easter is **computed**, not tabled: `XEvent.easter` is the Meeus/Jones/Butcher Gregorian computus, nine lines
of integer arithmetic, checked against the published Western Easter dates for 2026–2035 (5 Apr, 28 Mar,
16 Apr, 1 Apr, 21 Apr, 13 Apr, 28 Mar, 17 Apr, 9 Apr, 25 Mar — all ten exact). A ten-year table would be wrong
in 2036; the formula is right in every year the device will run. It is the **Western** date: Orthodox Easter
follows the Julian reckoning and can fall up to five weeks later.

<table>
<tr>
<td align="center"><img src="docs/images/10-event_xmas_day.png" width="240"><br><b>Christmas week</b><br>2026-12-25</td>
<td align="center"><img src="docs/images/10-event_new_year_day.png" width="240"><br><b>New Year</b><br>2027-01-01</td>
<td align="center"><img src="docs/images/10-event_good_friday.png" width="240"><br><b>Easter</b><br>Good Friday 2026-04-03</td>
</tr>
</table>

Those three are real captures with the calendar date set and no plate forced, so they prove the date mapping
rather than the resource. A fourth fixture, Easter Tuesday (2026-04-07), correctly falls back to spring.

**A December in summer gets a hot Christmas.** The season already carries the hemisphere, so
`plateFor(event, season)` swaps two festive plates when the month lands in SUMMER: a eucalyptus-and-red-gum
Christmas and a gold-ribbon New Year, both with no snow, holly or evergreen.

<table>
<tr>
<td align="center"><img src="docs/images/10-event_xmas_south.png" width="240"><br><b>Christmas, southern</b><br>hot December</td>
<td align="center"><img src="docs/images/10-event_newyear_south.png" width="240"><br><b>New Year, southern</b><br>gold, dry, warm</td>
</tr>
</table>

Those two are fixture captures (`EVENT` and `SEASON` forced) because the simulator reports no position, so the
hemisphere branch cannot be reached there; the derivation itself is `XSeason.isSouthern()` on
`Position.getInfo()` latitude, the same call the seasonal plates use.

**Outside the window, summer wears the summer plate.** 27–30 December, and any summer day with no dated
event (Jan–Feb in the south, Jun–Aug in the north), used to fall through `autoPlate`'s final `return 0` —
the base holly plate, snow on a Melbourne summer. `autoPlate` now returns plate 7 (the eucalyptus/red-gum
art) for SUMMER, so the southern summer and the northern one both wear a summer scene.

## Install

1. Connect the watch by USB — it mounts as a drive with a `GARMIN\APPS` folder.
2. Copy `WoodlandXmas.prg` from a release into `GARMIN\APPS`.
3. Pick **WoodlandXmas** from the watch's app list, or set it as the watch face.

### Choosing a plate: the watch's own **Customize** menu, and the phone

There is no gesture on the face. Plate choice is a normal Connect IQ setting, and the face has no input
delegate at all — the side button and a held touch do nothing to it.

- **On the watch:** Watch Face menu → **Customize** (the system entry `AppBase.getSettingsView()` adds;
  API 3.2+). `XSettings.mc` returns a `Menu2` list — Auto, Woodland, Spring, Autumn, Winter, Christmas,
  New Year, Easter, Summer Christmas, Summer New Year — with the current choice marked.
- **On the phone:** Garmin Connect / the Connect IQ store app / Garmin Express, from the same list in
  `ciq/resources/settings/settings.xml`. Both UIs edit the same `Application.Properties` value (`Plate`:
  0 = Auto, 1..9 = plate index + 1), so there is one source of truth and no `Application.Storage` record of
  our own.

`Hemisphere` (phone settings only: Auto / Northern / Southern) overrides `Position.getInfo()`, for a watch
that never receives a position fix — the Venu Sq 2 has no GPS of its own, and a missing fix otherwise reads
as northern forever.

The face re-reads both on its minute tick, so a change lands within a minute with no restart, and so does
the date: midnight rolls the plate over instead of waiting for the next launch.

`WoodlandXmas.iq` is the store-style bundle of the same build. Released images contain no signing key and no
fixture values: `DevData.PREVIEW`, `PROBE`, `CYCLE_BG`, `MEMPROBE` must be `false` and `SEASON`/`EVENT` must
be `-1`; `tools/make.py build --release` and `tools/release.py` refuse otherwise (a build with `EVENT = 2`
compiles Easter into the binary and the date is never asked again).

## Building and checking it

Needs the Connect IQ SDK and a developer key. The key is **gitignored and must stay that way** — a committed
key cannot be un-leaked by a later commit, only rotated; this repository's history was rewritten with
`git filter-repo` to purge one before it was ever published.

```
python tools/make.py build            # simulator build -> ciq/out/WoodlandXmas.prg
python tools/capture_face.py --push   # build, push to the simulator, capture 1:1
python tools/sweep_values.py          # min / mid / max of every reading, one sheet
python gen/row_bottoms.py --capture out/face.png   # baseline gate: 12 runs against the design
python tools/make.py build --release  # release/WoodlandXmas.prg + .iq (refuses any DevData fixture)
python tools/release.py --version v1.0.0
```

The glyph generator also needs the design's type face (Urbanist) at the path in `gen/make_xmas_glyphs.py`.
That font is not redistributable, so glyph regeneration and its determinism check run only on a machine that
has it; the accents generator reads tracked artwork and is checked on every push.

## Guarded by

- **Every commit, locally:** `pre-commit install` → gitleaks, private-key detection, trailing whitespace,
  large-file check.
- **Every push and PR, in CI:** gitleaks over the **full history** (a key deleted later is still leaked),
  `black` + `flake8`, accents-table determinism, and hygiene rules that fail on a tracked signing key, a
  committed `.prg`/`.iq`, or a `PREVIEW` build behind a tag.
- **Release:** cut locally, because CI must never hold the signing key — `tools/release.py` verifies a clean
  tree, `PREVIEW = false`, builds, tags, publishes, and attaches both artefacts.
