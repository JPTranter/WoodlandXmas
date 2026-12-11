# Independent review of my type against NB3's layer — and what it got right

Two models that did not write the render were asked to compare my reproduction with the design's own text
layer: `anthropic/claude-opus-5.5` and `google/gemini-3.1-pro-preview`. Artifact: `out/text_compare.png`
(three 3× panels — NB3 / mine / NB3-cyan-mine-red). Prompts and replies: `out/text_review*.md`,
`gen/ask_review.py`.

Per the standing rule, **no claim was relayed without checking it against a measurement.**

## Round 1 — the claims, and the verdicts

| claim | verdict | my measurement |
|---|---|---|
| "mine is hairline/Thin, stroke about one third of the reference" (both models) | **false** | median stroke as a share of ink height: design 22.2–25.0 %, mine 20.9–29.6 % — equal or heavier, and on `140` identical at 23.3 % |
| "Panel 2 is not Urbanist Medium / hollow outline / the overlay comes from a different render path" (Claude) | **false** | one script, one path; the overlay is the same layer tinted |
| "the gap after the `1` in `140` is a spacing bug" (both) | **false** | the design's own boxes are `1` at x 44..56 and `40` at 63..102 — a 6 px gap exists in the reference too; the difference is that the design's `1` is 13 px wide against Urbanist's 9 |
| "the colon dots are much smaller, 4–5 px against 11" (Claude) | **true** | design dots **14 × 15**, mine **11 × 11** |
| "the `1` is a bare stem where the reference has a flag/base" | **true** | design `1` **13 px wide**, mine **9** |
| "the bevel and shadow are weaker than the reference" | **true** at the time | the reference's dark-rim share is 3–9 % of ink; a hard-rim bevel gave mine 40–85 % *dark* — see below |
| "`45,678` is wider, `18:47` narrower" | **true** | +8 px and −7 px at panel scale |

## The one that mattered

The pair of models could not name it, but chasing "wire-thin" found a real defect: **a hard 1–2 px rim covers
about 60 % of a 5 px stroke**, so every small run was being painted almost entirely in rim colour — measured at
**66–85 % dark pixels** against the design's 3–9 %. That is why the type read hollow while its stroke width was
correct.

Fixed by replacing the hard rims with a **lambert emboss from the glyph's own blurred height field**: the fill
colour survives in the interior and the light falls only where the surface turns. Re-measured:

| group | design mean / % dark | mine mean / % dark |
|---|---|---|
| clock | 159.6 / 9.3 % | 169.6 / 5.2 % |
| date | 180.5 / 3.2 % | 161.1 / 9.2 % |
| 140 | 167.2 / 4.5 % | 167.7 / 8.6 % |
| 45,678 | 165.9 / 4.8 % | 171.3 / 6.7 % |
| 99.9 | 148.4 / 6.4 % | 171.1 / 6.4 % |
| sun times | 151.3 / 4.8 % | 163.9 / 13.2 % |

Also fixed from the review: the colon, which Urbanist draws with squarer, lighter dots — its mask is dilated
2 px so the dots are **14 × 14** in a 45 px box against the reference's **14 × 15** in 47.

## Round 3 — the same reviewer, after the fix

The "hollow / hairline" complaint is gone. What remains is honest and small:

- **position: same** — left edges align, worst offset about 2 px;
- **height: same** within 1–2 px on all 20 runs;
- **width: within a few px** except `45,678` (+8), `18:47` (−7), `31` (−7), all letterform or tracking
  differences, not placement;
- **weight**: reviewer still reads mine as lighter (*"Semibold/Bold"* against my Medium) even though the
  measured stroke is equal or heavier — the difference is the reference's hard 1 px specular rim, which ours
  renders soft;
- **letterforms**: Urbanist's bare-stem `1`, squarer colon, rounder `2`/`3` bowls. These cannot be fixed by
  tuning; they are the face.

## Verdict

The reproduction is **faithful in position and size** — 20 of 20 runs land in the design's own boxes to within
2 px of ink height — and its weight measures correct. It is **not identical** in letterform or bevel hardness,
and it does not need to be: the value positions come from `Layout.mc`, and the shipped glyphs come from this
atlas, which is generated at each ink size. What the review changed is real: the emboss replaced a bevel that
was quietly hollowing every small run.
