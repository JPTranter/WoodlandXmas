# Woodland Xmas

A Garmin Connect IQ watch face for the Venu Sq 2 (320 × 360), built from the "wood / pine-leaf Christmas"
design generated with Nano Banana 3 on 2026-12-11.

    python tools/make.py build          # build for the simulator (venusq2m)
    python tools/make.py sim            # build, push to the simulator, capture the panel
    python tools/make.py verify         # measure a capture against the design panel
    python tools/make.py push           # copy the release build to a connected watch

Design target: `docs/design/woodfloor_panel_2.png` (1:1 panel) and its 2× copy. That panel is the SPEC —
palette, rows, ornament and field shapes come from it, measured, never eyeballed.

## State at the first commit

The project builds. Its `source/` is the working machinery lifted from `VenuSq2Readouts` (view, layout,
segment drawing, fonts, simulator capture) so the build and the capture loop are proven from commit one.
**The skin still draws the previous face**; the wood design is wired in stage by stage — see `docs/PLAN.md`.

- `docs/SPEC.md` — the target: palette, measured rows, every readout with its measured size, the ink floor.
- `docs/PLAN.md` — the build-up order, with the gate that has to pass at each stage.

Watch out: this is a device face. An element that looks right at 2× is judged at 1:1 on a 320 × 360
capture, and the ink floor is 26 watch px for a reading, 30–32 px for a primary value, 62 px for the clock.
