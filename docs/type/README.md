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
