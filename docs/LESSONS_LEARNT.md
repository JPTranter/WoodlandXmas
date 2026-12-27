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

## 16. A reading's unit is part of the reading, not of the drawing code

`temperatureUnits == STATUTE` converted the value to Fahrenheit, and the view drew the literal `°C`: a US
wrist read **`69.8 °C`**. The fix is not a better label at the draw call — the data path carries the unit
(`"fahrenheit" => ...`, `"imperial" => ...`) and the view draws whatever the value says it is. Any reading
whose unit depends on a device setting must ship its unit beside its number.

**Rule:** convert and label in the same place, and pass the unit through the dictionary. A literal unit
string in the view is a defect waiting for the first non-metric wrist.

## 17. `distanceUnits` is a branch that has to exist

`distance(cm, imperial)` accepted the imperial flag and never used it: the body divided by 100 000 whatever
the flag said, so every statute wrist got a kilometre figure labelled `km`. The branch is one divisor -
100 000 cm to a kilometre, 160 934 to a mile - and it must be taken in integer centimetres
(`(cm * 10) / per`) so no Float rounding reaches a glyph. `mi` measured 20 px against `km`'s 26, so the
statute string is narrower and cannot overflow the row.

**Rule:** a conversion parameter that is not in the arithmetic is a reading that is wrong for a whole class
of user, and the compiler cannot see it.

## 18. One clock rule for every row that shows a time

The clock was reduced mod 12 and zero-padded (`03:05`, no am/pm) while the sun row stayed 24-hour (`19:45`
beside it). A 12-hour user could not tell morning from evening, and the two rows disagreed about what time
format the watch was set to.

**Rule:** one helper (`hhmm(h, m, is24)`) formats every time on the face; a 12-hour time takes **no** leading
zero and carries its meridiem. Both rows must change or neither does.

## 19. A bitmap atlas is a closed character set, and a missing glyph is a silent 6 px hole

`mi`, `°F` and `am`/`pm` needed characters the unit atlas did not have (`i`, `F`, `a`), and `run()` advances
the pen 6 px and draws nothing when a glyph is absent — the label ships as a gap, not as a build error.
Adding them at the END of the charset keeps every existing resource id stable; only three new PNGs appeared
(`xgf_unit_7..9`). The generator also de-duplicated only the weekday substring, so a repeat elsewhere would
have emitted two rows with the same key — it now de-duplicates every atlas.

**Rule:** before writing a new label, check the atlas charset; a new character is a generator change first,
and it is appended, never inserted.

## 20. No reading draws nothing - including the temperature

Weather with no cached conditions defaulted `t10 = 0`, so the face drew a confident `0.0 °C`. This is the
heart-rate-zone-0 mistake in another row: a default value is indistinguishable from a measurement.

**Rule:** carry a `hasWeather` flag (or a null) and skip the value AND its unit together. A blank slot is
honest; `0.0` is a claim.

## 21. Centre a row whose width changes with a setting

The clock was pinned to its ink-left (x 48) because every string it drew was 5 glyphs wide. A 12-hour string
is three or four (`3:05` measured 175 px against `23:59`'s 222), so a pinned left edge slides the face's
most important row a third of a screen left. Centring on the design's own ink box (x 45..273, centre 159)
reproduces x 48 for the widest 24-hour string and keeps both modes on the plate's axis.

**Rule:** a row that changes width with a device setting is positioned from its centre, and the centre comes
from the design layer, not from a corner that happened to fit one string.

## 22. A gate tuned to one label reports a false failure on another

The baseline gate's `degC` row measures the design's `°C` box. On a statute capture the same row reported
`-8 <-- UNIT NOT ATTACHED` for `°F`, while measuring the unit band directly gave ink 285..298 against digits
280..299 — one pixel, correctly attached. The `F` has a flat bottom where `C` overshoots, and the gate's
fixed window and threshold turned that into a failure.

**Rule:** a gate row is a promise about one LABEL, so name the label in the row or locate the unit by its ink
run; and when a gate and a direct measurement disagree, re-measure a band before "fixing" the layout.

## 23. Loading the whole atlas is the memory cost, not the glyph count

Adding 36 weekday glyphs took the small atlas to 73 bitmaps, and `initialize()` loaded every glyph of every
atlas: **111.0 KB of a 123.9 KB watch-face budget, and the next allocation threw.** Loading a glyph on first
draw and caching it measured **78.4 KB used with 46.5 KB free** on the same build - 33 KB better than the face
had before the feature, at ~18 resident characters instead of 135.

**Rule:** load a bitmap where it is first drawn; a face needs the characters on one screen, not the atlas.

## 24. An out-of-memory throw names the next allocation, not the cause

The stack was `heartRate() -> ActivityMonitor.getHeartRateHistory` inside a `try/catch` - a sensor call with
nothing to do with the shortage, and the `try` swallowed nothing because the failure is an allocation, not a
sensor refusal. Read the message: `Error: Out Of Memory Error`. Get it by running `monkeydo.bat` with
`capture_output=True` and a timeout, or the simulator shows only the "!" icon and the cause stays a guess.

**Rule:** do not debug the function the stack points at until the error TEXT says what failed.

## 25. A capture at 25 s does not prove a build fits

The over-budget build drew the face for 25-30 s and then died, so three captures of a working face were taken
from a build that could not survive a minute. The status bar (111.0/123.9 kB) was right the whole time.

**Rule:** before calling a memory-hungry build good, leave it up for at least one readings refresh (a minute),
and read the simulator's own figures rather than inferring from a frame.

## 26. Four plates cost 350 KB of flash and almost nothing of the heap

All four seasonal plates are packed into the `.prg` (1,362,428 -> 1,712,588 B) and exactly one is loaded:
**80,176 B used of 126,880**. Holding all four in RAM at once measured **82,440 B** - 2.3 KB more, so `loadResource`
on a 320x360 RGBA plate costs about 755 B of app heap, not the 230 KB the pixel count implies: the pixels live
in the drawable pool, outside `usedMemory`.

**Rule:** price a bitmap by MEASURING `usedMemory` with it loaded, not by width x height x 2. And still load
only the one you draw - the cheap-looking cost is not zero, and the four-plate delta is the wrong thing to
budget from when every additional bitmap moves the same way.

## 27. A `.bat` is not quiet just because the parent has no console

`monkeydo.bat` runs its deployer as a JAVA process, and java allocates its OWN console window even when the
batch file was started with `CREATE_NO_WINDOW`; that window then takes the foreground over the user's work.
`CREATE_NO_WINDOW` cannot be combined with `CREATE_NEW_CONSOLE`, and `DETACHED_PROCESS` cannot either, so the
route that works is `CREATE_NEW_CONSOLE` plus `STARTUPINFO` with `STARTF_USESHOWWINDOW`/`SW_HIDE`: java then
inherits a hidden console and creates no window.

**Rule:** when a launcher's child is a different runtime, check for a window from THAT runtime, not from the
one you started.

## 28. Easter is nine lines of arithmetic, not a ten-year table

`XEvent.easter` implements the Meeus/Jones/Butcher Gregorian computus and matches the published Western dates
for 2026-2035 exactly (5 Apr, 28 Mar, 16 Apr, 1 Apr, 21 Apr, 13 Apr, 28 Mar, 17 Apr, 9 Apr, 25 Mar). The
watch already knows the year, so a table would be a 2036 bug with no way to verify it on a wrist, and the
Good Friday window falls out of the same comparison against `dayOfYear`.

**Rule:** when a date rule is periodic, implement the rule and verify it against a published decade; only table
what cannot be computed.

## 29. A seasonal prompt must name what to REMOVE, not only what to add

The New Year plate came back carrying the Christmas holly and red berries, because the prompt described frost,
gold sparks and ribbons without saying the evergreen garland goes away - the same carving makes the previous
season the model's default. Adding "NO holly, NO red berries, NO pine cones ... the garland becomes slim gold
ribbon and bare frosted sprigs" produced a plate that reads as New Year at a glance.

**Rule:** for each variant, say what the reference has that this one must not, and name the material it is
replaced with.

## 30. A list of "no"s is weaker than a substitution

The southern New Year plate came back with holly and pine cones **twice**. The first prompt listed the
exclusions ("NO holly, NO pine, NO evergreen garland") and the model kept them; the second attempt said
"EVERY green garland is REMOVED ... the sprays are replaced by thin gold ribbon, bare dry grass stems and the
carved wood itself" and the render came back gold, dry and green-free first time.

**Rule:** for an image variant, state the REMOVAL as a substitution - what goes, and what takes its place.
A negative list leaves the model a hole to fill with what the reference already shows.

## 31. A watch face receives a HELD touch, not a tap

> Superseded by 33: the tap/hold cycling this measured was removed; plate choice is now the system's
> Customize settings view (`getSettingsView()`), which the wearer reaches from the Watch Face menu.

`WatchFaceDelegate` exposes `onTap` and `onPress` and nothing else - there is no `onHold` for a face. Measured
with synthetic presses on the simulator, the device is the other half of the story: 0.08 s and 0.5 s presses
changed nothing, 1.0 s and 1.4 s presses advanced the plate. The system swallows a brief touch and delivers a
knuckle-length one as a click to `onTap`, so "touch and hold for a second" is exactly the gesture that works -
and a design that relies on a light tap does nothing at all.

**Rule:** measure the input path before designing the gesture; the callback set and the delivered events are
two different facts.

## 32. A saved choice needs a day stamp and a re-check, not just a flag

> Superseded by 33: the seven-day pin (`XOverride`, `Application.Storage`) was removed. The choice is now a
> Property, set from the watch's settings menu or the phone, and it holds until it is changed - an explicit
> choice needs no expiry.

The plate pin is two `Application.Storage` values - the index and the day number (`Time.now().value() / 86400`)
- and the expiry is re-evaluated on every minute tick, so a face that is never taken off the wrist reverts after
seven days instead of only at its next launch. Verified three ways: the plate survives a restart, a pinned
plate reverts when the fixture fakes a seven-day-old stamp, and cycling through AUTO clears it early.

**Rule:** persist the moment a choice was made, not a boolean, and re-check the rule while the app is running.

## 33. A watch face's settings are getSettingsView(), not a gesture on the face

A face's main view cannot take input and cannot push views, so any "gesture to change something" has to ride
`WatchFaceDelegate.onTap`/`onPress` - which the system also delivers for ordinary button presses. That is how
a press for the backlight could advance and pin the plate, and leave the wrist on Easter in December.

`AppBase.getSettingsView()` is the sanctioned on-watch configuration: return `[Menu2, Menu2InputDelegate]`
and the system adds the entry to the Watch Face menu (Customize). The same values go in
`resources/settings/properties.xml` + `settings.xml` for the phone side, so both UIs write one
`Application.Properties` value and nothing is kept in `Application.Storage`. A write from your own settings
view does NOT raise `onSettingsChanged()` (that is for phone pushes), so the face re-reads the Property on
its minute tick - which also makes the date roll over at midnight without a restart.

**Rule:** configuration belongs in the platform's settings framework (Property + settings view); never
overload an input the system already uses for something else.

## 34. A release gate must name EVERY fixture, not the one called "preview"

`tools/make.py` refused a `--release` build while `DevData.PREVIEW` was true, and let `EVENT`, `SEASON`,
`PIN_AGE`, `PROBE`, `CYCLE_BG`, `MEMPROBE` straight through. The southern-plate captures were made on the
watch with `EVENT` and `SEASON` forced; that binary then ignores the date and wears Easter forever, and the
gate called it a release. `release_refusals(fixture_flags())` now asserts the whole list, and both
`make.py build --release` and `release.py` call it.

**Rule:** when compile-time fixtures exist, the release gate enumerates them from the source and checks every
one against its derive-from-reality value - fail closed on a missing constant.

## 35. A date window has a day after it

The Christmas window is 24-26 December. On 27 December the dated check returns NONE and the seasonal
fallback decides - and the fallback was `return 0`, the base holly plate, so a Melbourne summer wore snow for
days every year. `autoPlate` now returns the summer plate (7) for SUMMER, in either hemisphere.

**Rule:** check the day after a date window, not only the days inside it.
