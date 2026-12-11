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
