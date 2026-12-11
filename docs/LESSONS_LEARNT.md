# Lessons learnt — WoodlandXmas

Each entry is a defect that reached the device, or a check that failed, and the rule that prevents the
repeat. Numbers are measured, not estimated.

---

## 1. Survey the sibling projects BEFORE porting — the donor can carry the defect

This face's machinery was lifted from `VenuSq2Readouts`, including its `readValues()`. That donor reads heart
rate as `Activity.getActivityInfo().currentHeartRate`, and it does **not** declare the `Sensor` permission —
because the SDK refuses `Sensor` for app type `watchface` (it requires `Background`, which a face cannot take).
So the donor's heart rate reads null, and the lift inherited a silently-broken reading.

`GarminSteampunkWatchface` had already solved it, four lines of code away from the same idea:

```
if (Toybox has :Activity) { ... act.currentHeartRate ... }
if (ActivityMonitor has :getHeartRateHistory) {
    var it = ActivityMonitor.getHeartRateHistory(null, true);   // newest first
    ... sample.heartRate != ActivityMonitor.INVALID_HR_SAMPLE ...
}
```

**Rule:** before porting a subsystem from a sibling project, grep ALL the sibling projects for that subsystem
and compare. The oldest face is not the reference; the one that ships and works is. A donor marked "proven"
proves its build, not every reading inside it.

## 2. A watch face cannot take the `Sensor` permission

Measured error: *"The following permission is invalid for app type 'watchface': 'Sensor' (unless the
'Background' permission is also selected)"*. So `Activity.getActivityInfo().currentHeartRate` is not a legal
primary source for a face on this SDK. Feature-detect (`has :Activity`, `ActivityMonitor has
:getHeartRateHistory`), fall back to history, and treat `ActivityMonitor.INVALID_HR_SAMPLE` as "no reading",
never as a value.

## 3. Body battery is not the charge

The rail is BODY BATTERY in the design; it was wired to `System.getSystemStats().battery`, so a charging watch
pinned the circle at one end and it read as "100 % body battery". Two different readings that look the same:
`COMPLICATION_TYPE_BODY_BATTERY` / `getBodyBatteryHistory()` for the rail, system battery for the `%` text.
Fall back to the charge only so the rail is never dead, and say which one is shown.

## 4. A Float is not a Number, and `Math.round()` does not make one

`System.Stats.battery` is a Float. `battery.toString()` drew `81` then `.` then `000` — the atlas has no
decimal point, so the wrist read **`81 000`**. Then `(Math.round(b) as Lang.Number)` still produced a Float,
and the wrist read **`100.0000`**.

**Rule:** convert with `Float.toNumber()` (defined to return a Number) after adding `0.5` to round, and build
the display STRING from whichever type arrives, so no cast at the draw call can reintroduce a tail.

## 5. No reading is not zone 1

With heart rate 0 the zone computation still ran and returned 1, lighting one capsule — a confident bar for an
absent reading. **Rule:** when the reading is absent, the indicator is absent: `if (hrv <= 0) zone = 0`.

## 6. A `Float`/`null` exception in one reading must not become a blank face

Every sensor call that can be refused by permission or absent hardware is wrapped in `try/catch`, and returns
a sentinel the drawing code understands. The crash-free face with one honest dash beats a face that fails to
draw because one API returned null.

## 7. The Venu Sq 2 has no drive letter, so a file copy cannot reach it

`push_to_watch.py --check` reported "no watch mounted" and was right: the device enumerates as **WPD/MTP**.
`tools/push_mtp.ps1` drives the Explorer shell namespace (device → Internal Storage → GARMIN\APPS →
`CopyHere`), then polls, because `CopyHere` is asynchronous over MTP. MTP also reports `Size 0` and a 1899
date for these items, so **the device cannot be asked which build it holds** — identify the binary by running
`strings` on the local `.prg` for a symbol only the new build has (`batteryText`, `bodyBattery`).

## 8. A face keeps running the old binary after a reinstall

A replaced `.prg` is only loaded when the app relaunches: switching to another face and back, or a restart.
Two rounds of "still the same problem" were the old instance, not the old file.

## 9. Capture a textured face by DENSITY, not by colour

A warm-colour bbox covers strap and case (measured 522 × 922 in a 739 × 1215 window, aspect 0.566). Counting
warm pixels per row and per column and taking the spans that clear a threshold isolates the screen exactly:
rows 310–668, columns 132–450 = the 320 × 360 panel.

## 10. Seed a path from its own start angle

Painting the travelled mid line, the pen was seeded at the fitted circle's **angle 0** instead of the rail's
start angle, so the first segment ran as one long chord across the whole face. The bug then cost an hour of
looking at the wrong thing: the baseline gate reported a line where no text was, and I "corrected" a gate
window for what turned out to be my own line.

## 11. Place by baseline, and do not measure a baseline through a descender

`y = BOTTOM − INK(atlas)` keeps a run's bottom where the design put it when an atlas is re-sized. And a bottom
measured WITH a descender is not a baseline: `45,678`'s comma reaches 268 while its digits end at 264, so
aligning rows to 268 lifted the numbers 4 px.

## 12. A unit is half its value's size — judge it on its top, not its bottom

`bpm`, `km`, `°C` ship at 13 px against 26 px values by design. Judging them against the design's own (larger)
units reports a size difference as a placement error. Judge the cap top against the design, and the
attachment to the value, not the bottom.

## 13. Render the extremes before claiming a layout

`tools/sweep_values.py` renders min, mid and max of every reading. It found the marker at both ends of the
rail, the widest strings, and a stray line that only appeared above 0 % battery — none of which a single
fixture shows.

## 14. A generator is only deterministic where its inputs exist

The glyph generator needs the design's Urbanist font, which is not redistributable, so CI cannot run it. Gate
what CI CAN reproduce (the accents table, which is arithmetic) and report pixel-byte drift as information:
LANCZOS resampling differs between Pillow builds, and gating on bytes fails on a library update that changes
nothing anyone can see.

## 15. Prove which build is on the wrist before debugging the code

Twice the fix was correct and the device showed the old behaviour. `strings release/WoodlandXmas.prg | grep
batteryText` answers "did the right binary get built and pushed" in one second. Establish that first.
