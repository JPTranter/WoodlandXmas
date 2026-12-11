# Layers, derived from the chosen face — 2026-12-11

Five layers derived from `docs/design/woodfloor_2.jpg` by REFERENCE-CONDITIONED edit: the face is passed as
the only input reference and one element is asked for per call, at the position and size it already has.

    python gen/nb3_derive_layers.py --face out/woodfloor_2.jpg --out out/face2_layers

Five calls: plate $0.0731, chrome $0.0786, icons $0.0795, accents $0.0641, text $0.0609 — **$0.356**, plus
$0.085 for the icons re-run. All 1824 × 2264 RGBA, one canvas.

## Proof that it is one drawing this time

A five-image reply from one prompt is five drawings (see the source project's lesson 36). This route avoids
that, and the check is a pixel comparison, not an impression:

| test | result |
|---|---|
| mean absolute difference, stack vs the chosen face | **6.9 / 255** |
| pixels within 24 / 255 | **92.2 %** |
| pixels off by more than 64 | 2.7 % |
| text ink centroid vs chrome ink centroid | **5.6, 2.5 watch px** |
| text runs inside a chrome component | 13 of 13 (weak evidence: one frame encloses the face) |

## The layers, at panel scale (320 × 360, 1×)

| file | contents | alpha>0 |
|---|---|---|
| `plate_1x.png` | wood grain, scrollwork border, pine sprays, cones, holly, berries, and the recessed field shapes. No readouts, no fittings, no marks | 100 % |
| `chrome_1x.png` | **pure black line art**: every field outline, the scrollwork kerbs, the arc's two rails, the capsule outlines. Recolour at build time | 35.5 % |
| `icons_1x.png` | the seven marks: envelope, battery, heart, footprints, thermometer, sun-up, sun-down | 0.5 % |
| `accents_1x.png` | the stress arc with its bead, and the five-capsule zone bar with three lit | 5.3 % |
| `text_1x.png` | all typography, complete and clean: `Wed 31`, `23:59`, `140 bpm`, `45,678`, `99.9 km`, `21.0 °C`, `06:12`, `18:47`, `80%` | 16.6 % |

`panel_sheet.png` is all five side by side at 1:1 on a checker. `face_vs_stack.png` is the chosen face beside
the stacked layers; `stack_over_black.png` is the stack on black; `icons_overlay.png` tints the icon layer red
over the face, where every one of the seven lands on its counterpart.

## What went wrong once

The first icons call returned **only the envelope** — the other six marks are illustrations printed on the
wood, so "the small marks only" was read as "the one plain symbol". Enumerating all seven, with the reading
each one sits beside and "even the smallest mark must be emitted - it is a mark, not decoration", fixed it in
one call. The plate was checked and does **not** carry the marks, so nothing was double-drawn.

## Masters

The 1824 × 2264 masters (11.7 MB + 8.2 + 7.4 + 7.6 + 8.4 MB) stay in
`VenuSq2Readouts/out/face2_layers/` — 43 MB is not worth versioning. Only the 1× panel crops are committed
here, because 1× is the scale Connect IQ draws at and the scale the face will use.

## The icon layer DOUBLE-DRAWS five of its seven marks — measured 2026-12-11

Compositing all seven derived marks over the plate puts a larger, shifted copy on top of marks the plate
already has, and those copies collide with the values (`♥40 bpm`, `👣5,678`, a thermometer on `21.0`, sun
marks on `06:12` and `18:47`).

Proof, design against the plate alone in a text-free window around each mark:

| mark | design vs plate, max diff | verdict |
|---|---|---|
| heart | 12.0 / 255 | already printed in the wood |
| footprints | 7.0 | already in the wood |
| sun-up | 17.0 | already in the wood |
| sun-down | 20.3 | already in the wood |
| thermometer | 12.7 | already in the wood |
| battery | 94.0 | partly missing |
| envelope | 139.7 | **missing — the only mark the icon layer must supply** |

Cause: the plate brief asked for "the face with every readout erased and the wood and its ornament left
intact", and the printed marks ARE ornament — so they stayed. The separate icons call then re-emitted them at
its own positions and sizes.

Rule: **the icon layer is only for marks the plate does NOT carry.** Composite plate + chrome + accents + text
plus the envelope alone; adding the whole icon layer scores mean Δ 17.9/255 and looks wrong, envelope-only
scores 17.5 and looks right (`icons_double_draw.png`, panels: design / all seven / envelope only).

## No font matches the design's advances

The design's type was drawn, not typeset. Width at the design's own ink height, best-fit candidates:

| | `1` | `31` | `Wed` | `45,678` | `99.9` | `18:47` | `140` | `bpm` | `80%` | Σ abs err |
|---|---|---|---|---|---|---|---|---|---|---|
| **design** | **13** | **28** | **56** | **82** | **52** | **64** | **59** | **38** | **39** | — |
| Urbanist Medium | 7 | 22 | 67 | 102 | 51 | 66 | 55 | 57 | 40 | 70 |
| Urbanist SemiBold | 9 | 23 | 68 | 105 | 53 | 67 | 59 | 59 | 41 | 71 |
| Roboto Regular | 12 | 31 | 67 | 106 | 59 | 74 | 67 | 54 | 42 | 83 |
| Roboto Medium | 12 | 31 | 68 | 106 | 61 | 77 | 68 | 55 | 44 | 93 |
| Montserrat Medium | 11 | 28 | 79 | 118 | 63 | 73 | 68 | 64 | 46 | 123 |

Short strings want a WIDER face and long strings a NARROWER one, so no single face (and no uniform x-scale)
fits: the design's tracking is irregular. Urbanist Medium is the closest overall and is already the project's
`AP_SANS`; what remains is letterform, not measurement.
