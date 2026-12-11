# SPEC — Woodland Xmas, from `docs/design/woodfloor_panel_2.png`

Generated with `google/gemini-nano-banana-3` (OpenRouter Image API) from the blue-line panel guide plus a
locked readout list; source project `VenuSq2Readouts`, `docs/woodfloor/`. Every number here is measured on
the 1:1 panel, not read off the prompt.

## Panel

320 × 360, portrait, corner radius 8.5 px. Target device `venusq2m` (simulator) / `venusq2` (watch).

## Palette, measured on the panel

| role | hex | how it was measured |
|---|---|---|
| plate, dark timber | `#483018` | modal colour, 14.3 % of the panel |
| plate, shadowed grain | `#301818` | 9.5 % |
| grain, mid | `#603018` | 8.4 % |
| grain, light | `#604830` | 5.0 % |
| case / recess | `#180000` | 5.6 % |
| **ink, cream** | `#ECD39F` | mean of every pixel above luminance 185 |
| **brass** | `#A07852` | mean of 21 164 saturated warm pixels in the mid band |
| **holly red** | `#78432D` | mean of 6 252 red-dominant pixels (muted by the grain beneath) |

The renderer is not colour-faithful, so these are the colours the PANEL shows, not the values to write into
`Layout.mc`. Solve each one by render–measure–adjust on a 1:1 capture (see the source project's lessons).

## Rows, measured (bright-ink row bands)

| band y | height | contents |
|---|---|---|
| 24–54 | 31 | top ornament, envelope, battery mark |
| 56–79 | 24 | date line |
| 100–143 | 44 | clock |
| 146–158 | 13 | units under the clock |
| 191–218 | 28 | heart rate + five-capsule zone bar |
| 244–261 | 18 | steps · distance · temperature |
| 281–285 / 306–307 | 5 / 2 | sun times (the threshold cannot resolve gold on brown — measure these on a capture, not here) |

## The twelve readouts, and the size each must be RE-SET to

The panel's own sizes are not shippable: the model sets every value at 20–24 px, short of the floor.

| readout | in the panel | to ship |
|---|---|---|
| time `23:59` | 59 px | **62 px** ink (`AP_TIME_H`) |
| date `Wed 31` | 36 px | 26 px |
| heart rate `140 bpm` | 21–24 px | 30–32 px |
| steps `45,678` | 21–24 px | 30–32 px |
| distance `99.9 km` | 21–24 px | 30–32 px |
| temperature `21.0 °C` | 21–24 px | 30–32 px |
| sunrise `06:12` | below threshold | **26 px floor** |
| sunset `18:47` | below threshold | 26 px floor |
| battery `80%` | 13–16 px | 26 px floor |
| zone bar, 5 capsules | present, **1 lit** in the panel | 3 lit at zone 3 |
| stress arc + marker | present | drawn from geometry, no number |
| envelope mark | present | drawn on `UNREAD` |

**The floor is 26 watch px and it lives in code, not in a prompt.** The model obeyed a ratio-worded floor only
to 20–24 px; `Layout.mc` is where it is actually enforced, and a 1:1 capture is where it is checked.

## Data contract

Same as the source face — `DevData` fixtures in the units the DRAWING code consumes:

    TIME "23:59" · DATE "Wed 31" · HR 140 · STEPS 45678 · DIST 9990000 (cm → "99.9")
    ZONE 3 · BATTERY 80 · STRESS 80 · SUNRISE "06:12" · SUNSET "18:47"
    WEATHER 210 (tenths → "21.0") · UNREAD true

## Layers

To be derived from this panel by reference-conditioned edits (one layer per call — a five-image reply is five
drawings, not a split): `plate`, `chrome`, `icons`, `accents`, `text`. Gate: `layer_align` must show every text
run inside a field with a few px of offset, and the text layer's bbox must match the panel's own rows.
