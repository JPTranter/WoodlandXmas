# PLAN — build-up order

Each stage has a gate. Do not start the next stage until its gate passes on a 1:1 simulator capture.

## Stage 0 — machinery (done)

The view, layout, segment helpers, fonts and capture loop are lifted from `VenuSq2Readouts`, which already
builds and captures for this device. The face still draws the OLD skin.

**Gate:** `python tools/make.py build` → BUILD SUCCESSFUL. *Passed 2026-12-11.*
**Gate:** `python tools/make.py sim` produces a 320 × 360 capture. *Not yet run — the simulator must be
running first (`connectiq.bat` in the background); see the source project's render loop.*

## Stage 1 — plate and chrome

Replace the old ground with the measured wood plate (`#483018` family) and draw the field plates and rules
from `Seg.mc` primitives. No values yet.

**Gate:** capture, then sample the plate colour and confirm it lands within 1.5/255 per channel of what the
panel shows. Colours are solved by iteration, never converted from the hex.

## Stage 2 — readouts, one row at a time

Clock, then date, then the value rows, then the sun times and battery. Each row is drawn from the real font
atlas and checked against the panel's row band.

**Gate:** for every element, ink height ≥ its target in `docs/SPEC.md` and the row's ink bottom lands within
2 px of the panel's band.

## Stage 3 — ornament and assets

Icons, the zone pipe, the stress arc, holly/pine ornament and the envelope come from the derived layers as
PNG drawables, keyed to alpha at panel scale (1×, never 2×), plus vector fittings drawn in `Seg.mc`.

**Gate:** every sprite's ink box matches the panel's box; no opaque rectangle anywhere; alpha bimodal on the
downscaled ink.

## Stage 4 — state and data

Wire `readValues`, the NOAA sun fallback, the notification complication by id, and the zone/battery state.

**Gate:** `DevData.PREVIEW` false path checked; a field rendered with a value the preview does not use, so a
missing glyph cannot hide (it shows as boxes only on the device).

## Stage 5 — release

`PREVIEW` false, release build emits the `.iq`, push over MTP, confirm the size on the device, re-select the
face on the watch.
