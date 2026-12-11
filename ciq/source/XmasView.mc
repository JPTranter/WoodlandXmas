using Toybox.WatchUi;
using Toybox.Graphics;

// The Christmas / winter-forest skin.
class XmasView extends WatchUi.WatchFace {

    hidden const TIME_INK = 66;
    hidden const VAL_INK = 26;
    hidden const SMALL_INK = 21;
    hidden const UNIT_INK = 13;
    hidden const BATT_INK = 17;

    hidden var mPlate;
    hidden var mAccents;
    hidden var mTime;
    hidden var mVal;
    hidden var mSmall;
    hidden var mUnit;
    hidden var mBatt;
    hidden var mEnvelope;
    hidden var mArc;
    hidden var mCapLit;
    hidden var mCapOff;

    function initialize() {
        WatchFace.initialize();
        mPlate = WatchUi.loadResource(Rez.Drawables.XmasPlate);
        mEnvelope = WatchUi.loadResource(Rez.Drawables.XmasEnvelope);
        mArc = new [11]; mCapLit = new [5]; mCapOff = new [5];
        for (var i = 0; i < 11; i++) { mArc[i] = WatchUi.loadResource(XAccents.ARC[i]); }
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
        // the accents are FUNCTIONAL, not a still: the arc shows the body battery, the capsules the heart zone
        var lvl = DevData.BATTERY / 10;
        if (lvl < 0) { lvl = 0; }
        if (lvl > 10) { lvl = 10; }
        dc.drawBitmap(XAccents.ARC_X, XAccents.ARC_Y, mArc[lvl]);
        for (var c = 0; c < 5; c++) {
            var bmp = (c < DevData.ZONE) ? mCapLit[c] : mCapOff[c];
            dc.drawBitmap(XAccents.CAP_X + c * XAccents.CAP_PITCH, XAccents.CAP_Y, bmp);
        }
        // the message indicator only when there is an unread message
        if (DevData.UNREAD) {
            dc.drawBitmap(30, 28, mEnvelope);
        }

        run(dc, mTime, XGlyphs.TIME_METRIC, XLayout.CLOCK_X, XLayout.CLOCK_Y, DevData.TIME);
        run(dc, mSmall, XGlyphs.SMALL_METRIC, XLayout.DATE_X, XLayout.DATE_Y, DevData.DATE);
        // the unit belongs to the reading: one string, one size, its own spacing
        var hrEnd = run(dc, mVal, XGlyphs.VAL_METRIC, XLayout.HR_X, XLayout.HR_Y, DevData.HR.toString());
        run(dc, mUnit, XGlyphs.UNIT_METRIC, hrEnd + 4, XLayout.HR_Y + VAL_INK - UNIT_INK, "bpm");
        run(dc, mSmall, XGlyphs.SMALL_METRIC, XLayout.STEPS_X, XLayout.STEPS_Y, grouped(DevData.STEPS));
        var kmEnd = run(dc, mSmall, XGlyphs.SMALL_METRIC, XLayout.DIST_X, XLayout.DIST_Y, distance());
        run(dc, mUnit, XGlyphs.UNIT_METRIC, kmEnd + 4, XLayout.DIST_Y + SMALL_INK - UNIT_INK, "km");
        var degEnd = run(dc, mSmall, XGlyphs.SMALL_METRIC, XLayout.TEMP_X, XLayout.TEMP_Y, temperature());
        run(dc, mUnit, XGlyphs.UNIT_METRIC, degEnd + 4, XLayout.TEMP_Y + SMALL_INK - UNIT_INK, "°C");
        run(dc, mSmall, XGlyphs.SMALL_METRIC, XLayout.RISE_X, XLayout.RISE_Y, DevData.SUNRISE);
        run(dc, mSmall, XGlyphs.SMALL_METRIC, XLayout.SET_X, XLayout.SET_Y, DevData.SUNSET);
        run(dc, mBatt, XGlyphs.BATT_METRIC, XLayout.BAT_X, XLayout.BAT_Y, DevData.BATTERY.toString() + "%");
    }

    // DevData.DIST is CENTIMETRES, as ActivityMonitor reports it: 9990000 -> "99.9"
    function distance() {
        var cm = DevData.DIST;            // centimetres: 9990000 cm = 99.9 km
        var whole = cm / 100000;          // divided by 100 (metres) before, which lost the scale
        var tenth = (cm % 100000) / 10000;
        return whole.toString() + "." + tenth.toString();
    }

    // DevData.WEATHER is TENTHS of a degree: 210 -> "21.0", -300 -> "-30.0"
    function temperature() {
        var t = DevData.WEATHER;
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
