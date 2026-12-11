# Metal type: gradient, bevel and shadow — simulated by baking the atlas

`gen/make_bevel_font.py` renders the glyph atlas with the design's own metal treatment baked in.

## Why it must be baked

`drawText` paints a glyph in ONE colour, so a vertical gradient cannot be done at draw time; a bevel faked
with three offset draws costs three passes per text run every frame. The atlas is generated offline, so the
whole treatment is free at runtime — the face still draws one bitmap glyph per character.

## Measured off the design's own text layer (masters at 5.7 px per watch px)

| property | measured |
|---|---|
| fill gradient | `#E1C48D` at the top → `#E9CC96` sheen at 40 % → `#BB975F` at 90 % |
| specular rim, top-left edges | `#FFF7D6`, about 1 watch px wide |
| dark rim, bottom-right edges | `#593717`, about 1 watch px |
| outer shadow | soft, offset +1 / +2 watch px, low opacity |
| ink height of the clock glyph | 303 master px = **53 watch px** (the design's own clock is under our 62) |

## Files

- `bevel_proof2.png` — five variants at 2× on the real plate: flat / gradient / +bevel / +shadow / +wood texture.
- `bevel_vs_design.png` — the two best variants against **the design's own digit at 1:1**, cropped and scaled to
  the same 62 px ink height. This is the comparison that decides.

Measured on the simulated result: `#E2C58E` / `#E2C48E` / `#C3A169` at 10 / 50 / 90 % of ink height, against
the design's `#E1C48D` / `#E1C28B` / `#BB975F` — the top two stops within 1-2 units, the bottom about 8 light.

## What still differs

The design's bevel is 1–2 px and brighter, and its fill is lighter than the texture-multiplied variant. The
closest single treatment is **variant D** (gradient + 1 px bevel + soft shadow); the textured variant E is
faithful in grain but reads muddy at 30 px value size.

The treatment is size-dependent: a 1 px rim is half the relative stroke on a 30 px value that it is on a 62 px
clock, so each atlas is generated at the ink size it ships.

## Polarity: the type was INSET, and that was a sign error — fixed 2026-12-11

The user's report was exact: *"your text looks like it is inset in the wood, where the original is more bold
and protrudes."* Two independent sign errors caused it, both in how the light was applied:

1. `emboss_shade` computed `lam = -(gx + gy)`. For a raised glyph the height field CLIMBS into the glyph, so
   a top edge has `gy > 0` and a left edge `gx > 0`; brightening the top-left therefore needs `lam ∝ +(gx+gy)`.
   Negated, it lights the glyph as if it were cut into the wood.
2. `bevel()` painted the specular colour on the bottom-right edge and the dark colour on the top-left — the
   two masks were swapped relative to the light, so even the hard rim argued for an engraving.

Both fixed. The rim is now also gated by size: a 1 px rim covers about 60 % of a 5 px stroke, so it is applied
to the clock only and the values rely on the emboss alone.

Final treatment, per run: **fill gradient `#E1C48D → #E9CC96 → #B29055`, emboss `k = 0.35`, 1 px specular
top-left + 1 px dark bottom-right on runs of 40 px ink or more, soft shadow +1/+2, clock set Bold with a 1 px
dilation, values and small runs SemiBold.** Re-measured against the design's own ink:

| group | design mean / % dark | mine mean / % dark |
|---|---|---|
| clock | 159.6 / 9.3 % | 169.6 / 8.4 % |
| date | 180.5 / 3.2 % | 168.2 / 3.9 % |
| 140 | 167.2 / 4.5 % | 170.0 / 2.0 % |
| 45,678 | 165.9 / 4.8 % | 167.8 / 4.3 % |
| 99.9 | 148.4 / 6.4 % | 169.7 / 4.7 % |
| 21.0 | 155.3 / 4.7 % | 166.8 / 1.6 % |
| sun times | 151.3 / 4.8 % | 166.3 / 2.1 % |

`emboss_variants.png` is the four-way test that chose it (design / soft emboss / emboss + rim / Bold + rim);
`final_vs_design.png` is the composite against the design. Still open: the design's brass chrome (ours is black
line art, to be recoloured at build) and its harder outer contour on the glyphs.

## The drop shadow: three bugs deep — fixed 2026-12-11

"Not enough of a drop shadow" was three separate faults, each hiding the next:

1. **The shadow's canvas was a fixed 8 px** larger than the mask. Once `dy` and blur grew past that, the tail
   was clipped: the shadow ended 4 rows below the glyph where the design's runs to 8.
2. **The auto-fit measured the shadow as ink.** It fitted the composed ALPHA height to the run box, so a bigger
   shadow just shrank the glyph — the shadow could never grow. It now fits the BRIGHT ink and lets the shadow
   overflow the box.
3. **The run boxes include the design's own shadow.** Fitting ink to the box made every glyph ~3 px too tall
   and pushed its bottom below the design's. The target is now the design's bright ink box, not the run box.

The design's shadow, measured below the clock at x = 250 from y164 (delta against the plate):
`+35, −23, −52, −37, −33, −22, −16, −10, 0` — peak −52 at 2 rows, gone by 8.
Mine now: peak −38 at the first shadow row, reaching 5 rows, with a soft 2 px halo contour (dilate 2, blur 1.3,
`#120A04`) beneath it. Shadow settings: colour `#0A0A06`, alpha 250, offset +2 / +5, blur 3.6.

The remaining gap is softness, not reach: the design's shadow hugs the stroke and its highlight edge is softer
than mine. The composite against the design now measures mean Δ 19.6 / 255, 76 % of pixels within 24.

`shadow_zoom.png` is the 4× clock and `140 bpm` comparison; `final_vs_design.png` the whole face.

## Six defects from the user's read of the composite — 2026-12-11

| complaint | cause | fix |
|---|---|---|
| `80%` too small | the design set it at **14 px** ink | set to the 26 px floor → 61 × 25 measured |
| day and date too small | the design set `Wed 31` at **21 px** | set to 26 px floor → 101 × 24 |
| sunrise drawn in two parts | I had grounded NB3's own runs, and NB3 split `06:12` into `06:1` + `2` | every string is now ONE run; the gap is gone |
| steps too far right | a wider run centred on the design's box drifts right | runs are now **left-aligned** to the design's ink left edge |
| envelope has no drop shadow | the icons layer is a raw PNG with no shadow | the mark is composited through the same shadow pass (blur 2.2, +1/+3, 95 %) |

Measured on my layer: `80%` 61 × 25 at x 253..313, `Wed 31` 101 × 24 at x 114..214, `06:12` one run 53 wide.

**The cost, stated plainly:** these three runs are now ~1.9× the design's own size, so the composite against the
design measures mean Δ **29.0 / 255**, worse than the 19.6 before the change. That is the floor colliding with a
layout that ignored it — `80%` now ends at x 313 of 320, and `Wed 31` runs 12 px past the design's right edge.
Both fit the panel; neither fits the design's field. Widening those two fields is `Layout.mc` work, not render
work.

Still under the floor and untouched because they were not on the list: `99.9` (19), `21.0` (18), `06:12` and
`18:47` (18), and the units (`bpm` 18, `km` 14, `°C` 15).

## Size as a RATIO of the panel, and centred — 2026-12-11

An absolute 26 px floor was the wrong instrument: 26 px is a different proportion at every row, so it upscaled
the small runs and, combined with left alignment, pushed them off their centres. Size is now taken from the
design's own ratio of panel height, and every run is centred on the design's ink box, both axes.

| reading | design, % of 360 | applied | note |
|---|---|---|---|
| clock | 18.33 % | 18.61 % | |
| heart rate | 7.22 % | 7.22 % | |
| steps | 6.67 % | 6.67 % | |
| date | 5.83 % | 6.11 % | |
| distance | 5.28 % | 5.28 % | |
| temperature, sun times | 5.00 % | 5.00 % | |
| units `bpm` / `km` / `°C` | 5.00 / 3.89 / 4.17 % | same | a unit is not a reading |
| **battery** | **3.89 %** | **5.00 %** | the one deliberate uplift: it was the only reading below the body |

Centre error, measured in tight windows: **−0.5 to 0 px** horizontally and vertically on every run (`140`
−0.5/−0.5, `99.9` 0/−0.5, `21.0` −0.5/0, `45,678` 0/−0.5).

The −5 px vertical error every run had before this was the placement using the glyph's composite height —
shadow included — as if it were ink. The bright ink box is now carried out of the renderer separately.

Composite against the design: mean Δ **22.1 / 255** (19.6 when every reading was at the design's own size; the
difference is the battery uplift).
