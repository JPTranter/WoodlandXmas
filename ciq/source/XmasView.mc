using Toybox.WatchUi;
using Toybox.Graphics;
using Toybox.Math;
using Toybox.Lang;
using Toybox.System;
using Toybox.Time;
using Toybox.Time.Gregorian;

// The Christmas / winter-forest skin.
class XmasView extends WatchUi.WatchFace {

    hidden const TIME_INK = 66;
    hidden const VAL_INK = 26;
    hidden const SMALL_INK = 21;
    // The rendered ink, not the generator's declared size: every glyph image carries a 2 px outline
    // and a 5 px drop shadow, so a "13 px" unit draws 18 px tall. Measured on a 1:1 capture
    // (216..232 against a drawn y of 211).
    hidden const UNIT_INK = 18;
    hidden const BATT_INK = 17;
    // gap between the clock and its am/pm mark, measured in the same units as the atlas advances
    hidden const MER_GAP = 4;

    hidden var mPlate;
    hidden var mAccents;
    hidden var mTime;
    hidden var mVal;
    hidden var mSmall;
    hidden var mUnit;
    hidden var mBatt;
    hidden var mEnvelope;
    hidden var mArcBase;
    hidden var _v as Lang.Dictionary or Null;
    hidden var _auto = 0;      // the plate the DATE asks for
    hidden var _shown = -1;    // the plate whose bitmap is loaded right now
    hidden var _lastMin = -1;
    hidden var mCapLit;
    hidden var mCapOff;

    function initialize() {
        WatchFace.initialize();
        // ONE plate is loaded, not seven: the resource compiler packs all of them into the .prg, and only
        // today's costs memory (measured: 80,176 B with one resident, 82,440 B with four).
        repick();
        mEnvelope = WatchUi.loadResource(Rez.Drawables.XmasEnvelope);
        mCapLit = new [5]; mCapOff = new [5];
        mArcBase = WatchUi.loadResource(XAccents.ARC_BASE);
        for (var j = 0; j < 5; j++) {
            mCapLit[j] = WatchUi.loadResource(XAccents.CAP_LIT[j]);
            mCapOff[j] = WatchUi.loadResource(XAccents.CAP_OFF[j]);
        }
        // Glyphs are loaded ON FIRST USE, not all at initialize(). Measured: the small atlas alone is 73
        // bitmaps at ~521 B each, and a face needs ~18 of them for one language; loading the whole atlas
        // pushed the app over its heap and it died with "Out Of Memory Error" in an unrelated sensor call.
        mTime = {};
        mVal = {};
        mSmall = {};
        mUnit = {};
        mBatt = {};
    }

    //! Plate indices. The Plate setting stores the index + 1 (see settings.xml), so the order is stable on
    //! purpose: appending is safe, reordering is not.
    function plateFor(index as Lang.Number) {
        if (index == 1) { return Rez.Drawables.XmasPlateSpring; }
        if (index == 2) { return Rez.Drawables.XmasPlateAutumn; }
        if (index == 3) { return Rez.Drawables.XmasPlateWinter; }
        if (index == 4) { return Rez.Drawables.XmasPlateChristmas; }
        if (index == 5) { return Rez.Drawables.XmasPlateNewYear; }
        if (index == 6) { return Rez.Drawables.XmasPlateEaster; }
        if (index == 7) { return Rez.Drawables.XmasPlateChristmasSouth; }
        if (index == 8) { return Rez.Drawables.XmasPlateNewYearSouth; }
        return Rez.Drawables.XmasPlate;
    }

    //! The index the DATE chooses. A dated plate beats the season; a December in summer is the south.
    //! Summer has no dated event, and its plate is 7 - the eucalyptus/red-gum art drawn for a hot December,
    //! which is a summer plate wherever it is worn. (The old fallback here returned 0, the holly plate, so
    //! every day of a southern summer outside the Christmas window wore a snowy winter scene.)
    function autoPlate(event as Lang.Number, season as Lang.Number) as Lang.Number {
        if (event == XEvent.CHRISTMAS) { return (season == XSeason.SUMMER) ? 7 : 4; }
        if (event == XEvent.NEWYEAR) { return (season == XSeason.SUMMER) ? 8 : 5; }
        if (event == XEvent.EASTER) { return 6; }
        if (season == XSeason.SPRING) { return 1; }
        if (season == XSeason.AUTUMN) { return 2; }
        if (season == XSeason.WINTER) { return 3; }
        return 7;               // SUMMER
    }

    //! Choose the plate for right now and load it if it changed: the Plate setting if the wearer picked
    //! one, otherwise the date's own. Called at startup and on every minute tick, so a face left on the
    //! wrist rolls over at midnight and picks up a settings change with no restart.
    function repick() as Void {
        var now = Gregorian.info(Time.now(), Time.FORMAT_SHORT);
        var y = DevData.PREVIEW ? DevData.YEAR : now.year;
        var mo = DevData.PREVIEW ? DevData.MONTH : now.month;
        var da = DevData.PREVIEW ? DevData.DAY : now.day;
        _auto = autoPlate(XEvent.current(y, mo, da), XSeason.current(mo));
        var forced = XSettings.plateIndex();
        var want = (forced >= 0) ? forced : _auto;
        if (want != _shown) {
            _shown = want;
            mPlate = WatchUi.loadResource(plateFor(want));
        }
    }

    //! Which plate is worn right now, for the probe and for a test that has no eyes.
    function plateIndex() as Lang.Number {
        return _shown;
    }

    //! One atlas glyph, loaded once. `cache` is the empty dictionary for that atlas, `table` its
    //! char -> ResourceId map from XGlyphs.
    function glyph(cache, table, c as Lang.Number) {
        var g = cache[c];
        if (g != null) {
            return g;
        }
        var rid = table[c];
        if (rid == null) {
            return null;
        }
        g = WatchUi.loadResource(rid);
        cache[c] = g;
        return g;
    }

    function onLayout(dc) {
    }

    function onShow() {
    }

    function onHide() {
    }

    function onUpdate(dc) {
        dc.setColor(Graphics.COLOR_TRANSPARENT, Graphics.COLOR_BLACK);
        dc.clear();
        dc.drawBitmap(0, 0, mPlate);
        // The body battery is the CIRCLE on the rail's mid line, not a fill: the rail (outline + mid
        // line) is always drawn whole, and only the marker travels. Drawn, not cropped, because one
        // frozen instance cannot sit anywhere along the path.
        dc.drawBitmap(XAccents.ARC_X, XAccents.ARC_Y, mArcBase);
        var v = values();
        // The rail is body battery (the design's reading); the percentage text is the watch's charge.
        var pct = v["bodyBattery"] as Lang.Number;
        if (pct < 0) { pct = 0; }
        if (pct > 100) { pct = 100; }
        // Only the TRAVELLED part is painted - as 1 px SEGMENTS along the fitted arc, not fat dots and not
        // isolated pixels: a dot thickens the artwork's line and isolated pixels leave it stippled, so the
        // rail's own line and ticks stay visible beyond the marker.
        var frac = pct / 100.0;
        if (frac > 0.0) {
            var steps = 64;
            dc.setColor(XAccents.LINE_LIT, Graphics.COLOR_TRANSPARENT);
            // Start ON the rail at ANG0. Seeding the pen at angle 0 (the circle's rightmost point, far off
            // the rail) drew one long chord across the whole face before the first on-arc segment.
            var a0 = XAccents.ANG0 * (3.14159265 / 180.0);
            var px = XAccents.ARC_X + XAccents.CIRCLE_CX + Math.round(XAccents.CIRCLE_R * Math.cos(a0));
            var py = XAccents.ARC_Y + XAccents.CIRCLE_CY + Math.round(XAccents.CIRCLE_R * Math.sin(a0));
            for (var i = 1; i <= steps; i++) {
                var t = i / steps.toDouble();
                if (t > frac) {
                    break;
                }
                var a2 = (XAccents.ANG0 + t * (XAccents.ANG1 - XAccents.ANG0)) * (3.14159265 / 180.0);
                var nx = XAccents.ARC_X + XAccents.CIRCLE_CX + Math.round(XAccents.CIRCLE_R * Math.cos(a2));
                var ny = XAccents.ARC_Y + XAccents.CIRCLE_CY + Math.round(XAccents.CIRCLE_R * Math.sin(a2));
                dc.drawLine(px, py, nx, ny);
                px = nx;
                py = ny;
            }
        }
        var ang = XAccents.ANG0 + frac * (XAccents.ANG1 - XAccents.ANG0);
        var rad = ang * (3.14159265 / 180.0);
        // A filled disc in the artwork's own marker colour is barely brighter than the mid line it sits on,
        // so on the wrist it read as a gap in the line rather than a marker. Ring it in the rail's darkest ink.
        var mx = XAccents.ARC_X + XAccents.CIRCLE_CX + Math.round(XAccents.CIRCLE_R * Math.cos(rad));
        var my = XAccents.ARC_Y + XAccents.CIRCLE_CY + Math.round(XAccents.CIRCLE_R * Math.sin(rad));
        dc.setColor(XAccents.MARK_RING, Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(mx, my, XAccents.MARK_R + 1);
        dc.setColor(XAccents.MARK_COLOUR, Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(mx, my, XAccents.MARK_R);
        for (var c = 0; c < 5; c++) {
            var bmp = (c < (v["zone"] as Lang.Number)) ? mCapLit[c] : mCapOff[c];
            dc.drawBitmap(XAccents.CAP_X + c * XAccents.CAP_PITCH, XAccents.CAP_Y, bmp);
        }
        // the message indicator only when there is an unread message
        if (v["unread"] as Lang.Boolean) {
            dc.drawBitmap(30, 28, mEnvelope);
        }

        // The clock is CENTRED on the design's own ink box (x 45..273, centre 159), not pinned to an x
        // corner: a 12-hour string is shorter ("3:05"), and pinning its left edge would slide the most
        // important row a third of a screen left. am/pm is drawn in the unit atlas and included in the
        // width, so both modes keep the same visual mass.
        var ts = v["time"] as Lang.String;
        var mer = v["meridiem"] as Lang.String;
        var tw = textWidth(XGlyphs.TIME_METRIC, ts);
        if (mer.length() > 0) { tw += MER_GAP + textWidth(XGlyphs.SMALL_METRIC, mer); }
        var tEnd = run(dc, mTime, XGlyphs.TIME_GLYPH, XGlyphs.TIME_METRIC, XLayout.CLOCK_CX - tw / 2,
                       XLayout.CLOCK_BOTTOM - TIME_INK, ts);
        if (mer.length() > 0) {
            // the am/pm mark is set in the SMALL atlas, not the unit atlas: a 13 px mark is the size the
            // user has already said is unreadable at arm's length, and this one decides whether "3:05" is
            // morning or evening
            run(dc, mSmall, XGlyphs.SMALL_GLYPH, XGlyphs.SMALL_METRIC, tEnd + MER_GAP, XLayout.CLOCK_BOTTOM - SMALL_INK, mer);
        }
        var dateText = v["date"] as Lang.String;
        run(dc, mSmall, XGlyphs.SMALL_GLYPH, XGlyphs.SMALL_METRIC,
            XLayout.DATE_CX - textWidth(XGlyphs.SMALL_METRIC, dateText) / 2,
            XLayout.DATE_BOTTOM - SMALL_INK, dateText);
        // Every run is placed by its BASELINE: y = the row's measured ink bottom - that atlas's ink
        // height, so re-sizing an atlas moves the ink up and leaves the bottom where the design put it.
        // A unit shares its value's baseline, so bpm / km / degrees never float off their digits.
        var hrY = XLayout.HR_BOTTOM - VAL_INK;
        var hrEnd = run(dc, mVal, XGlyphs.VAL_GLYPH, XGlyphs.VAL_METRIC, XLayout.HR_X, hrY, (v["hr"] as Lang.Number).toString());
        run(dc, mUnit, XGlyphs.UNIT_GLYPH, XGlyphs.UNIT_METRIC, hrEnd + 3, XLayout.HR_BOTTOM - UNIT_INK + XLayout.BPM_DY, "bpm");
        run(dc, mSmall, XGlyphs.SMALL_GLYPH, XGlyphs.SMALL_METRIC, XLayout.STEPS_X, XLayout.STEPS_BOTTOM - SMALL_INK,
            grouped(v["steps"] as Lang.Number));
        var kmEnd = run(dc, mSmall, XGlyphs.SMALL_GLYPH, XGlyphs.SMALL_METRIC, XLayout.DIST_X,
                        XLayout.DIST_BOTTOM - SMALL_INK, distance(v["dist"] as Lang.Number, v["imperial"] as Lang.Boolean));
        run(dc, mUnit, XGlyphs.UNIT_GLYPH, XGlyphs.UNIT_METRIC, kmEnd + 3, XLayout.DIST_BOTTOM - UNIT_INK + XLayout.KM_DY,
            (v["imperial"] as Lang.Boolean) ? "mi" : "km");
        // No weather is drawn as nothing: a confident "0.0 °C" for a watch that has no forecast is a
        // wrong reading, not a placeholder.
        if (v["hasWeather"] as Lang.Boolean) {
            var degEnd = run(dc, mSmall, XGlyphs.SMALL_GLYPH, XGlyphs.SMALL_METRIC, XLayout.TEMP_X,
                             XLayout.TEMP_BOTTOM - SMALL_INK, temperature(v["weather"] as Lang.Number));
            run(dc, mUnit, XGlyphs.UNIT_GLYPH, XGlyphs.UNIT_METRIC, degEnd + 3, XLayout.TEMP_BOTTOM - UNIT_INK + XLayout.DEG_DY,
                (v["fahrenheit"] as Lang.Boolean) ? "°F" : "°C");
        }
        run(dc, mSmall, XGlyphs.SMALL_GLYPH, XGlyphs.SMALL_METRIC, XLayout.RISE_X, XLayout.RISE_BOTTOM - SMALL_INK,
            v["sunrise"] as Lang.String);
        run(dc, mSmall, XGlyphs.SMALL_GLYPH, XGlyphs.SMALL_METRIC, XLayout.SET_X, XLayout.SET_BOTTOM - SMALL_INK, v["sunset"] as Lang.String);
        run(dc, mBatt, XGlyphs.BATT_GLYPH, XGlyphs.BATT_METRIC, XLayout.BAT_X, XLayout.BAT_BOTTOM - BATT_INK,
            batteryText(v["battery"]));

        // Development probe: the figures the atlas costs, drawn where they can be photographed. No filled
        // band: a black rectangle over the plate defeats the wood-density panel detector, and the capture
        // then fails before anyone can read the numbers.
        if (DevData.MEMPROBE) {
            var st = System.getSystemStats();
            dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
            run(dc, mSmall, XGlyphs.SMALL_GLYPH, XGlyphs.SMALL_METRIC, 12, 184, (st.usedMemory as Lang.Number).toString());
            run(dc, mSmall, XGlyphs.SMALL_GLYPH, XGlyphs.SMALL_METRIC, 12, 208, (st.freeMemory as Lang.Number).toString());
            run(dc, mSmall, XGlyphs.SMALL_GLYPH, XGlyphs.SMALL_METRIC, 12, 232, (st.totalMemory as Lang.Number).toString());
        }
    }

    // The readings, refreshed when the minute changes: a watch face redraws every second, but only the
    // clock can change that often and the rest costs sensor reads.
    function values() as Lang.Dictionary {
        var m = System.getClockTime().min;
        if (_v == null || m != _lastMin) {
            // The plate is re-derived on the minute tick: the date rolls over at midnight, and a settings
            // change - chosen on the watch or pushed from the phone - arrives without a restart.
            repick();
            _v = XData.read();
            _lastMin = m;
        }
        return _v as Lang.Dictionary;
    }

    // The battery is the one reading whose type has bitten twice (a Float printed as "100.0000"), so the
    // STRING is built here from whichever type arrives, rather than trusting a cast at the draw call.
    function batteryText(val) as Lang.String {
        var n = 0;
        if (val instanceof Lang.Float) {
            n = ((val as Lang.Float) + 0.5).toNumber();
        } else if (val instanceof Lang.Number) {
            n = val as Lang.Number;
        }
        if (n < 0) { n = 0; }
        if (n > 100) { n = 100; }
        return n.toString() + "%";
    }

    // ActivityMonitor distance is CENTIMETRES, so the divisor decides the unit: 100000 cm to a kilometre,
    // 160934 to a mile. Tenths are taken in integer centimetres so no Float rounding reaches the glyphs.
    function distance(cm as Lang.Number, imperial as Lang.Boolean) {
        var per = imperial ? 160934 : 100000;
        var tenths = (cm * 10) / per;
        return (tenths / 10).toString() + "." + (tenths % 10).toString();
    }

    // temperature arrives in TENTHS of a degree: 210 -> "21.0", -300 -> "-30.0"
    function temperature(t10 as Lang.Number) {
        var t = t10;
        var neg = t < 0;
        if (neg) { t = -t; }
        var s = (t / 10).toString() + "." + (t % 10).toString();
        if (neg) { s = "-" + s; }
        return s;
    }

    // width of a run in the atlas's own advances - a missing glyph advances 6, exactly as run() does, so a
    // width and a draw never disagree
    function textWidth(metrics, text) as Lang.Number {
        var w = 0;
        for (var i = 0; i < text.length(); i++) {
            var m = metrics[text.substring(i, i + 1).toCharArray()[0].toNumber()];
            w += (m == null) ? 6 : m[2];
        }
        return w;
    }

    // 45678 -> "45,678": the design groups thousands, and toString() never will
    function grouped(n) {
        var s = n.toString();
        var out = "";
        var count = 0;
        for (var i = s.length() - 1; i >= 0; i--) {
            out = s.substring(i, i + 1) + out;
            count++;
            if (count % 3 == 0 && i > 0) { out = "," + out; }
        }
        return out;
    }

    // one string, drawn glyph by glyph from the bitmap tables; returns the pen so a unit can hug its value
    function run(dc, cache, table, metrics, x, y, text) {
        var pen = x;
        for (var i = 0; i < text.length(); i++) {
            var c = text.substring(i, i + 1).toCharArray()[0].toNumber();   // the tables are keyed by number
            var m = metrics[c];
            if (m == null) {
                pen += 6;
                continue;
            }
            var g = glyph(cache, table, c);
            if (g != null) {
                dc.drawBitmap(pen + m[0], y + m[1], g);
            }
            pen += m[2];
        }
        return pen;
    }
}
