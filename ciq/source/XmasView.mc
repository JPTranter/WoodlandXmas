using Toybox.WatchUi;
using Toybox.Graphics;

// The Christmas / winter-forest skin.
class XmasView extends WatchUi.WatchFace {

    hidden var mPlate;
    hidden var mAccents;
    hidden var mTime;
    hidden var mVal;
    hidden var mSmall;

    function initialize() {
        WatchFace.initialize();
        mPlate = WatchUi.loadResource(Rez.Drawables.XmasPlate);
        mAccents = WatchUi.loadResource(Rez.Drawables.XmasAccents);
        mTime = loadTable(XGlyphs.TIME_GLYPH);
        mVal = loadTable(XGlyphs.VAL_GLYPH);
        mSmall = loadTable(XGlyphs.SMALL_GLYPH);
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
        dc.drawBitmap(0, 0, mAccents);

        run(dc, mTime, XGlyphs.TIME_METRIC, XLayout.CLOCK_X, XLayout.CLOCK_Y, DevData.TIME);
        run(dc, mSmall, XGlyphs.SMALL_METRIC, XLayout.DATE_X, XLayout.DATE_Y, DevData.DATE);
        // the unit belongs to the reading: one string, one size, its own spacing
        run(dc, mVal, XGlyphs.VAL_METRIC, XLayout.HR_X, XLayout.HR_Y, DevData.HR.toString() + " bpm");
        run(dc, mVal, XGlyphs.VAL_METRIC, XLayout.STEPS_X, XLayout.STEPS_Y, grouped(DevData.STEPS));
        run(dc, mSmall, XGlyphs.SMALL_METRIC, XLayout.DIST_X, XLayout.DIST_Y, distance() + " km");
        run(dc, mSmall, XGlyphs.SMALL_METRIC, XLayout.TEMP_X, XLayout.TEMP_Y, temperature() + " °C");
        run(dc, mSmall, XGlyphs.SMALL_METRIC, XLayout.RISE_X, XLayout.RISE_Y, DevData.SUNRISE);
        run(dc, mSmall, XGlyphs.SMALL_METRIC, XLayout.SET_X, XLayout.SET_Y, DevData.SUNSET);
        run(dc, mSmall, XGlyphs.SMALL_METRIC, XLayout.BAT_X, XLayout.BAT_Y, DevData.BATTERY.toString() + "%");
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

    // one string, drawn glyph by glyph from the bitmap tables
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
    }
}
