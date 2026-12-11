using Toybox.WatchUi;
using Toybox.Graphics;
using Toybox.Math;
using Toybox.Lang;
using Toybox.System;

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
    hidden var _lastMin = -1;
    hidden var mCapLit;
    hidden var mCapOff;

    function initialize() {
        WatchFace.initialize();
        mPlate = WatchUi.loadResource(Rez.Drawables.XmasPlate);
        mEnvelope = WatchUi.loadResource(Rez.Drawables.XmasEnvelope);
        mCapLit = new [5]; mCapOff = new [5];
        mArcBase = WatchUi.loadResource(XAccents.ARC_BASE);
        for (var j = 0; j < 5; j++) {
            mCapLit[j] = WatchUi.loadResource(XAccents.CAP_LIT[j]);
            mCapOff[j] = WatchUi.loadResource(XAccents.CAP_OFF[j]);
        }
        mTime = loadTable(XGlyphs.TIME_GLYPH);
        mVal = loadTable(XGlyphs.VAL_GLYPH);
        mSmall = loadTable(XGlyphs.SMALL_GLYPH);
        mUnit = loadTable(XGlyphs.UNIT_GLYPH);
        mBatt = loadTable(XGlyphs.BATT_GLYPH);
    }

    // the generated tables hold ResourceIds; drawBitmap wants a loaded bitmap
    function loadTable(table) {
        var out = {};
        var keys = table.keys();
        for (var i = 0; i < keys.size(); i++) {
            var k = keys[i];
            out[k] = WatchUi.loadResource(table[k]);
        }
        return out;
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

        run(dc, mTime, XGlyphs.TIME_METRIC, XLayout.CLOCK_X, XLayout.CLOCK_BOTTOM - TIME_INK, v["time"] as Lang.String);
        run(dc, mSmall, XGlyphs.SMALL_METRIC, XLayout.DATE_X, XLayout.DATE_BOTTOM - SMALL_INK, v["date"] as Lang.String);
        // Every run is placed by its BASELINE: y = the row's measured ink bottom - that atlas's ink
        // height, so re-sizing an atlas moves the ink up and leaves the bottom where the design put it.
        // A unit shares its value's baseline, so bpm / km / degrees never float off their digits.
        var hrY = XLayout.HR_BOTTOM - VAL_INK;
        var hrEnd = run(dc, mVal, XGlyphs.VAL_METRIC, XLayout.HR_X, hrY, (v["hr"] as Lang.Number).toString());
        run(dc, mUnit, XGlyphs.UNIT_METRIC, hrEnd + 3, XLayout.HR_BOTTOM - UNIT_INK + XLayout.BPM_DY, "bpm");
        run(dc, mSmall, XGlyphs.SMALL_METRIC, XLayout.STEPS_X, XLayout.STEPS_BOTTOM - SMALL_INK,
            grouped(v["steps"] as Lang.Number));
        var kmEnd = run(dc, mSmall, XGlyphs.SMALL_METRIC, XLayout.DIST_X,
                        XLayout.DIST_BOTTOM - SMALL_INK, distance(v["dist"] as Lang.Number, v["imperial"] as Lang.Boolean));
        run(dc, mUnit, XGlyphs.UNIT_METRIC, kmEnd + 3, XLayout.DIST_BOTTOM - UNIT_INK + XLayout.KM_DY, "km");
        var degEnd = run(dc, mSmall, XGlyphs.SMALL_METRIC, XLayout.TEMP_X,
                         XLayout.TEMP_BOTTOM - SMALL_INK, temperature(v["weather"] as Lang.Number));
        run(dc, mUnit, XGlyphs.UNIT_METRIC, degEnd + 3, XLayout.TEMP_BOTTOM - UNIT_INK + XLayout.DEG_DY, "°C");
        run(dc, mSmall, XGlyphs.SMALL_METRIC, XLayout.RISE_X, XLayout.RISE_BOTTOM - SMALL_INK,
            v["sunrise"] as Lang.String);
        run(dc, mSmall, XGlyphs.SMALL_METRIC, XLayout.SET_X, XLayout.SET_BOTTOM - SMALL_INK, v["sunset"] as Lang.String);
        run(dc, mBatt, XGlyphs.BATT_METRIC, XLayout.BAT_X, XLayout.BAT_BOTTOM - BATT_INK,
            batteryText(v["battery"]));
    }

    // The readings, refreshed when the minute changes: a watch face redraws every second, but only the
    // clock can change that often and the rest costs sensor reads.
    function values() as Lang.Dictionary {
        var m = System.getClockTime().min;
        if (_v == null || m != _lastMin) {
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

    // ActivityMonitor distance is CENTIMETRES: 9990000 -> "99.9"
    function distance(cm as Lang.Number, imperial as Lang.Boolean) {
        var whole = cm / 100000;          // divided by 100 (metres) before, which lost the scale
        var tenth = (cm % 100000) / 10000;
        return whole.toString() + "." + tenth.toString();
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
    function run(dc, glyphs, metrics, x, y, text) {
        var pen = x;
        for (var i = 0; i < text.length(); i++) {
            var c = text.substring(i, i + 1).toCharArray()[0].toNumber();   // the tables are keyed by number
            var m = metrics[c];
            if (m == null) {
                pen += 6;
                continue;
            }
            var g = glyphs[c];
            if (g != null) {
                dc.drawBitmap(pen + m[0], y + m[1], g);
            }
            pen += m[2];
        }
        return pen;
    }
}
