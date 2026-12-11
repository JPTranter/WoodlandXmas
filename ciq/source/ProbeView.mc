using Toybox.WatchUi;
using Toybox.Graphics;
using Toybox.Lang;

// Hue probe: nine substrate candidates and three anchors, full screen. A separate app (its own
// manifest, probe.jungle), so the shipping face is untouched and the probe can be deleted from the
// watch after the measurement.
//
// Each swatch carries its index in seven-segment geometry, and the anchors are labelled K (black),
// C (the current substrate) and W (white) so a photograph can be exposure- and white-balance
// corrected. Labels are drawn in the ink colour, which is dark enough for every candidate.
class ProbeView extends WatchUi.WatchFace {

    const COLS = 3;
    const CELL_W = 106;
    const CELL_H = 100;
    const COL_PITCH = 107;   // 2 x 107 + 106 = 320 exactly, so the swatches span the panel width
    const ROW_PITCH = 100;
    const ANCHOR_Y = 300;
    const ANCHOR_H = 60;
    const DIGIT_W = 36;
    const DIGIT_H = 58;
    const DIGIT_T = 7;

    var _font as Graphics.FontType or Null;

    function initialize() {
        WatchFace.initialize();
    }

    function onLayout(dc as Graphics.Dc) as Void {
        _font = WatchUi.loadResource(Rez.Fonts.LcdSmall) as Graphics.FontType;
    }

    function rgb(c as Lang.Array) as Lang.Number {
        return ((c[0] as Lang.Number) << 16) | ((c[1] as Lang.Number) << 8) | (c[2] as Lang.Number);
    }

    function cell(dc as Graphics.Dc, x as Lang.Number, y as Lang.Number, w as Lang.Number,
                  h as Lang.Number, c as Lang.Array) as Void {
        var v = rgb(c);
        dc.setColor(v, v);
        dc.fillRectangle(x, y, w, h);
        dc.setColor(Layout.INK, Graphics.COLOR_TRANSPARENT);
        dc.drawRectangle(x, y, w, h);
    }

    function onUpdate(dc as Graphics.Dc) as Void {
        var i = 0;
        while (i < 9) {
            var x = (i % COLS) * COL_PITCH;
            var y = (i / COLS) * ROW_PITCH;
            cell(dc, x, y, CELL_W, CELL_H, ProbeData.HUES[i]);
            dc.setColor(Layout.INK, Graphics.COLOR_TRANSPARENT);
            Seg.digit(dc, x + (CELL_W - DIGIT_W) / 2, y + (CELL_H - DIGIT_H) / 2,
                      DIGIT_W, DIGIT_H, DIGIT_T, i + 1);
            i += 1;
        }
        i = 0;
        while (i < 3) {
            var x = i * COL_PITCH;
            cell(dc, x, ANCHOR_Y, CELL_W, ANCHOR_H, ProbeData.ANCHORS[i]);
            if (_font != null) {
                // label ink comes from ProbeData: the substrate colour reads on the black anchor,
                // the ink colour on the other two. A ternary mixing Array and Number typed as
                // Number at runtime and crashed the app, so the value is a table, not a choice.
                dc.setColor(rgb(ProbeData.ANCHOR_INK[i]), Graphics.COLOR_TRANSPARENT);
                dc.drawText(x + CELL_W / 2, ANCHOR_Y + ANCHOR_H / 2, _font,
                            ProbeData.ANCHOR_LABELS[i],
                            Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
            }
            i += 1;
        }
    }
}
