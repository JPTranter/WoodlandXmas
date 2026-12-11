# Connect IQ watch face review: English-region correctness (Venu Sq 2)

> Recorded review, kept as the input to the v0.2.0 i18n change (`tools/ask_claude_review.py`). What shipped
> differs in two places from the advice below, both measured on a capture:
>
> - **F3: the am/pm mark is set in the SMALL atlas (21 px), not the unit atlas.** At 13 px it is the size the
>   user has already called unreadable at arm's length, and it is the mark that decides whether `3:05` is
>   morning or evening. The widest 12-hour pair (`12:59 pm`) measures 253 px on a 320 px panel, so the row
>   still fits with the larger glyphs.
> - **F6: tenths of a degree stay.** The design's own row shows one decimal, so the fix is rounding half away
>   from zero rather than dropping to whole degrees; that removes the truncation noise without re-setting a
>   measured row.
>
> F8 (separators) and the date finding needed no change, as the review says.

## Correction to the brief before the findings

The small-atlas list in the brief leaves out **`a`**. In `gen/make_xmas_glyphs.py`, `SIZES["small"]` is built from `dict.fromkeys("SunMonTueWedThuFriSat")`. That yields `S u n M o T e W d h F r i a t`, because "Sat" needs `a`. So the small atlas can already draw:

- `am` / `pm`
- `mi`
- `°F` (the `F` comes from "Fri")

The **unit** atlas (`"bpmk°C "`) has no `i`, `F` or `a`. Separately, `XmasView.run()` does not fail on a missing glyph. It advances `pen += 6` and draws nothing. Every "can't draw" case therefore ships as a silent gap, not a build error.

---

## 1. Findings

### F1 · BLOCKER: Fahrenheit value drawn with a "°C" label
**Mechanism.** `XData.read()` converts to °F when `settings.temperatureUnits == System.UNIT_STATUTE`, but the label is fixed.

**Evidence.** `XmasView.onUpdate` always draws the label `"°C"`:

```
run(dc, mUnit, XGlyphs.UNIT_METRIC, degEnd + 3, ..., "°C");
```

A US user with 21 °C weather sees "69.8 °C". The read dictionary does not carry the temperature unit, so the view cannot know it. Metric-temperature users are correct. This includes the UK, who typically pair miles with °C; Garmin stores the two settings separately.

**Fix, part 1: unit atlas.** In `gen/make_xmas_glyphs.py`, append the missing letters:

```python
"unit": (13, "SemiBold", "bpmk°C iF"),
```

This is also needed by F2.

**Fix, part 2: `XData.read()`.**

```monkeyc
var fahrenheit = (settings.temperatureUnits == System.UNIT_STATUTE);
...
"weather" => t10, "fahrenheit" => fahrenheit,
```

Also add `"fahrenheit" => false` to the `DevData.PREVIEW` dictionary.

**Fix, part 3: `XmasView.onUpdate`.**

```monkeyc
run(dc, mUnit, XGlyphs.UNIT_METRIC, degEnd + 3, XLayout.TEMP_BOTTOM - UNIT_INK + XLayout.DEG_DY,
    (v["fahrenheit"] as Lang.Boolean) ? "°F" : "°C");
```

**CHECK.**
- Generated `ciq/source/XGlyphs.mc` contains `70 => [` in `UNIT_METRIC`, plus a `70 => Rez.Drawables.XgfUnit8` line.
- A simulator capture with temperature units set to statute shows a fully drawn `°F`, with no 6 px gap after `°`.

### F2 · MAJOR: statute-distance users get km
**Mechanism.** `XmasView.distance(cm, imperial)` ignores its `imperial` parameter. The label is the literal `"km"`. This is wrong for every user whose `distanceUnits` is statute (US, UK, and some Canadian users).

**Evidence.**
- `distance()` body: `var whole = cm / 100000;` with no branch.
- `onUpdate`: `run(dc, mUnit, ..., kmEnd + 3, ..., "km");`

**Fix.** This depends on the `i` added to the unit atlas in F1.

```monkeyc
// ActivityMonitor distance is CENTIMETRES. 100000 cm = 1 km, 160934 cm = 1 mi.
// Truncate to tenths (unchanged km behaviour); cm*10 fits a Number up to ~2100 km.
function distance(cm as Lang.Number, imperial as Lang.Boolean) as Lang.String {
    var per = imperial ? 160934 : 100000;
    var tenths = (cm * 10) / per;
    return (tenths / 10).toString() + "." + (tenths % 10).toString();
}
...
run(dc, mUnit, XGlyphs.UNIT_METRIC, kmEnd + 3, XLayout.DIST_BOTTOM - UNIT_INK + XLayout.KM_DY,
    (v["imperial"] as Lang.Boolean) ? "mi" : "km");
```

**Width at 320 px.** A distance in miles never has more digits than the same distance in km. `mi` (`i` is narrow) is no wider than `km`. So statute fits wherever metric fits.

**CHECK.**
- `distance(1609344, true)` returns `"10.0"`, and `distance(1609344, false)` returns `"16.0"`.
- In `XGlyphs.mc`, the sum of `UNIT_METRIC[109][2] + UNIT_METRIC[105][2]` is ≤ `UNIT_METRIC[107][2] + UNIT_METRIC[109][2]`.

### F3 · MAJOR: a 12-hour clock with no am/pm and a 24-hour-style leading zero
**Mechanism.** `XData.read()` reduces the hour mod 12, then pads it. A 12-hour user sees "03:05" with no indication of morning or evening. Every 12-hour English convention writes "3:05".

**Evidence.** In `XData.read()`:

```
"time" => pad2(hh) + ":" + pad2(clock.min)
```

There is no meridiem key, and the time atlas is digits plus `:` only.

**Fix, part 1: `XData`.** Use lowercase am/pm. Every letter is already in the small atlas, and lowercase is standard UK/Australia/NZ style and accepted in the US.

```monkeyc
function hhmm(h as Lang.Number, m as Lang.Number, is24 as Lang.Boolean) as Lang.String {
    if (is24) { return pad2(h) + ":" + pad2(m); }
    var h12 = h % 12;
    if (h12 == 0) { h12 = 12; }
    return h12.toString() + ":" + pad2(m);
}
...
"time" => hhmm(clock.hour, clock.min, settings.is24Hour),
"meridiem" => settings.is24Hour ? "" : ((clock.hour < 12) ? "am" : "pm"),
```

Delete the `hh` block, and add `"meridiem" => ""` to `PREVIEW`.

**Fix, part 2: `XmasView`.** Right-align the clock to its four-digit design width, so dropping the leading zero does not leave a hole on the right.

```monkeyc
function textWidth(metrics, text) as Lang.Number {
    var w = 0;
    for (var i = 0; i < text.length(); i++) {
        var m = metrics[text.substring(i, i + 1).toCharArray()[0].toNumber()];
        w += (m == null) ? 6 : m[2];
    }
    return w;
}
...
var ts = v["time"] as Lang.String;
var tx = XLayout.CLOCK_X + textWidth(XGlyphs.TIME_METRIC, "00:00") - textWidth(XGlyphs.TIME_METRIC, ts);
var tEnd = run(dc, mTime, XGlyphs.TIME_METRIC, tx, XLayout.CLOCK_BOTTOM - TIME_INK, ts);
run(dc, mSmall, XGlyphs.SMALL_METRIC, tEnd + 4, XLayout.CLOCK_BOTTOM - SMALL_INK, v["meridiem"] as Lang.String);
```

**CHECK.**
- `hhmm(0,5,false)` returns `"12:05"`, `hhmm(12,5,false)` returns `"12:05"`, and `hhmm(15,5,false)` returns `"3:05"`.
- A 12-hour simulator capture at 15:05 shows `3:05pm` with all five glyphs inked.
- `tEnd + 4 + textWidth(SMALL_METRIC,"pm")` is ≤ 320. This last check needs `XLayout.CLOCK_X`; see section 3.

### F4 · MAJOR: the sun row is always 24-hour
**Mechanism.** Both sun-time paths format the raw 24-hour value. A 12-hour user sees a clock reading "7:30" next to a sunset of "19:45".

**Evidence.**
- `XData.read()`: `rise = pad2(g1.hour) + ":" + pad2(g1.min);` and the same pattern for `set`.
- `XData.sunTime()`: `return pad2(mins / 60) + ":" + pad2(mins % 60);`

**Fix.** Reuse `hhmm` from F3.

```monkeyc
rise = hhmm(g1.hour, g1.min, settings.is24Hour);   // likewise set
...
rise = sunTime(lat, lon, true, settings.is24Hour);
...
function sunTime(lat as Lang.Float, lon as Lang.Float, rising as Lang.Boolean, is24 as Lang.Boolean) as Lang.String {
    ...
    return hhmm(mins / 60, mins % 60, is24);
}
```

Do not add am/pm to this row. The sunrise and sunset positions already disambiguate, and adding the suffix risks overflowing the row width, which cannot be checked here.

**CHECK.** A 12-hour simulator capture shows sunset `7:45`, not `19:45`. A 24-hour capture is unchanged.

### F5 · MAJOR: no weather data is drawn as a confident "0.0 °C"
**Mechanism.** `t10` defaults to `0` when `Weather.getCurrentConditions()` or `.temperature` is null. The view cannot tell "no data" from "freezing".

**Evidence.**
- `XData.read()`: `var t10 = 0;`
- `XmasView.temperature()` formats that 0 as `"0.0"`.

**Fix.**

```monkeyc
var t10 = null;    // XData.read()
...
var tw = v["weather"];
if (tw != null) {                       // XmasView.onUpdate: skip value and unit together
    var degEnd = run(dc, mSmall, XGlyphs.SMALL_METRIC, XLayout.TEMP_X, XLayout.TEMP_BOTTOM - SMALL_INK,
                     temperature(tw as Lang.Number));
    run(dc, mUnit, XGlyphs.UNIT_METRIC, degEnd + 3, XLayout.TEMP_BOTTOM - UNIT_INK + XLayout.DEG_DY,
        (v["fahrenheit"] as Lang.Boolean) ? "°F" : "°C");
}
```

**CHECK.** A simulator capture with weather data cleared shows an empty temperature slot.

### F6 · MINOR: false-precision tenths of a degree, truncated not rounded
**Mechanism.** The forecast value is scaled to tenths with `.toNumber()`, which truncates toward zero. Celsius forecasts then show a meaningless ".0", and °F shows conversion noise ("69.8").

**Evidence.** `XData.read()`: `t10 = (t * 10.0).toNumber();`

**Fix.** Use whole degrees, rounded half away from zero.

```monkeyc
var tr = (t < 0) ? (t - 0.5).toNumber() : (t + 0.5).toNumber();
t10 = tr * 10;     // keeps temperature()'s contract
```

Then change `temperature()` to return `(t10 / 10).toString()`, with `-` handling via Number's own sign.

**CHECK.** 21 °C on statute draws `70°F`, and −3.4 °C on metric draws `-3°C`.

### F7 · MINOR: the generator can emit duplicate keys when the charset is edited
**Mechanism.** Only the weekday substring of `SIZES["small"]` is de-duplicated. Appending a letter that is already present would emit two rows with the same `ord(ch)` in `SMALL_GLYPH` / `SMALL_METRIC`. Examples are `i` or `a` (both already in the atlas) or month letters such as `e`.

**Evidence.** In `make_xmas_glyphs.py`:

```
"0123456789:.,%°C- " + "".join(dict.fromkeys("SunMonTueWedThuFriSat")) + "kmbp"
```

The `"kmbp"` tail is not de-duplicated.

**Fix.** In `main()`, change the charset line to:

```python
for name, (ink, inst, chars) in SIZES.items():
    chars = "".join(dict.fromkeys(chars))
```

**Is adding characters index-safe?** Yes, if they are appended at the end.
- The view keys glyphs by `ord(ch)`, not by index.
- Resource ids `Xgf<Name><i>` for existing indices do not change.
- New ids are appended to `drawables.xml` by the `'id="%s"' not in existing` test. This test cannot false-match `Xgf…1` against `Xgf…10` because the closing quote is included.

Inserting characters mid-string also works, since every PNG is rewritten and ids are reused by index. Removing characters leaves orphan `<bitmap>` entries in `drawables.xml`.

**CHECK.** `python gen/make_xmas_glyphs.py` prints `unit ink 13 9 glyphs`. No `%d =>` key appears twice inside any one table in `XGlyphs.mc`, for example:

```
grep -c "=> \[" ciq/source/XGlyphs.mc
```

compared against the sum of the per-atlas counts.

### F8 · NIT: comma grouping and decimal point
**Mechanism.** `grouped()` uses a comma, and `distance()` / `temperature()` use a point. This is correct for the US, UK, Ireland, English Canada, Australia, NZ and Singapore. The exceptions:
- **South Africa:** formal style is a space for thousands and a comma for decimals. Most English-speaking South Africans read comma/point without error.
- **India:** lakh grouping differs only at ≥ 100,000 ("1,00,000"). A step count almost never reaches that.

Neither can be detected: `systemLanguage` carries no country. Neither justifies a setting.

**Fix.** None.

**CHECK.** Not applicable.

### Not defects
- **Date.** "Wed 15" has no month, so there is no day/month order to misread. It is correct in every English region. Adding a month is where order would become a problem, and the face cannot learn date order:
  - `DeviceSettings` has no locale, region or date-format property.
  - The `systemLanguage` value for English does not separate US from UK.
  - If a month is ever wanted, use an abbreviated name, not a number. Both "15 Jan" and "Jan 15" read correctly to any English reader.
  - This needs `J A y l g O c N v D` appended to the small atlas.
  - Do not switch to `Gregorian.info(..., FORMAT_MEDIUM)` strings. Their characters follow the device language and would hit the atlas gap silently.
- **Week start.** `firstDayOfWeek` is irrelevant because nothing on the face shows a week.
- **Unit text.** "bpm", "km", "mi", "°C" and "°F" are the correct case conventions.
- **No app setting needed.** Every preference is either automatically detected (`is24Hour`, `distanceUnits`, `temperatureUnits`) or avoided by an order-free format (the date).

---

## 2. Implementation order

1. **F7, then the F1 generator change** (`"bpmk°C iF"`). Regenerate. Nothing visible changes and no existing ids move.
2. **F1**: the `fahrenheit` key, the label, and `PREVIEW`.
3. **F5**: the null temperature. It reuses F1's label line.
4. **F6**: whole-degree rounding.
5. **F2**: the distance value and the `mi` label. Depends on step 1.
6. **F3**: the `hhmm` helper, `meridiem`, and `textWidth`.
7. **F4**: the sun row. Depends on `hhmm` from step 6.

---

## 3. What I could not judge

| Question | Input that would settle it |
|---|---|
| Whether `3:05pm` fits to the right of the clock, and whether the clock is meant to be left-aligned, right-aligned or centred | `ciq/source/XLayout.mc` (`CLOCK_X`) and a 1:1 capture of the plate |
| Whether `DevData.TIME` / `DATE` already follow these formats | `ciq/source/DevData.mc` |
| That `CurrentConditions.temperature` is Celsius and numeric (the conversion assumes it) | `Toybox/Weather/CurrentConditions.html` in the local SDK docs |
| Peak memory headroom for two more unit glyphs (or ~10 small glyphs if months are added), since `loadTable` loads every bitmap at `initialize()` | The simulator's memory/peak report for `venusq2` |
| Whether Monkey C rejects a dictionary literal with duplicate keys (F7's failure mode) | The SDK's Monkey C language reference, or a compile with a deliberately duplicated key |
| How the Urbanist glyphs for `i` and `F` render through `make_bevel_font.compose_mask` | `gen/make_bevel_font.py` and the generated `xgf_unit_7.png` / `xgf_unit_8.png` |
| Garmin's native rounding convention for distance (I kept truncation to match today's km behaviour) | A capture of a stock Garmin face at a known distance |
