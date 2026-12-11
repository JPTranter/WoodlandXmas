using Toybox.WatchUi;
using Toybox.Graphics;
using Toybox.System;
using Toybox.Math;
using Toybox.Lang;

// Seven-segment geometry and the small LCD icons. Everything is drawn as shapes, so no numeral
// font is needed and every value is produced by code - nothing here can be pseudo-text.
module Seg {

    // lit segments per digit: a b c d e f g
    const MAP = [
        [1,1,1,1,1,1,0], // 0
        [0,1,1,0,0,0,0], // 1
        [1,1,0,1,1,0,1], // 2
        [1,1,1,1,0,0,1], // 3
        [0,1,1,0,0,1,1], // 4
        [1,0,1,1,0,1,1], // 5
        [1,0,1,1,1,1,1], // 6
        [1,1,1,0,0,0,0], // 7
        [1,1,1,1,1,1,1], // 8
        [1,1,1,1,0,1,1]  // 9
    ];

    // A segment is a thick line. Drawn as parallel lines rather than a filled rectangle: this is
    // the form the device renders reliably at these widths.
    // One segment: a stack of parallel lines, inset 1 px at each end so adjoining segments read as
    // separate LCD segments rather than a joined outline.
    function bar(dc as Graphics.Dc, x0 as Lang.Number, y0 as Lang.Number, x1 as Lang.Number,
                 y1 as Lang.Number, t as Lang.Number) as Void {
        var i = 0;
        while (i < t) {
            var o = i - (t / 2);
            if (y0 == y1) {
                dc.drawLine(x0 + 1, y0 + o, x1 - 1, y1 + o);
            } else {
                dc.drawLine(x0 + o, y0 + 1, x1 + o, y1 - 1);
            }
            i += 1;
        }
    }

    // Thick straight line with no end inset - used for the arc segments.
    function thick(dc as Graphics.Dc, x0 as Lang.Number, y0 as Lang.Number, x1 as Lang.Number,
                   y1 as Lang.Number, t as Lang.Number) as Void {
        var dx = x1 - x0;
        var dy = y1 - y0;
        var i = 0;
        while (i < t) {
            var o = i - (t / 2);
            if ((dx < 0 ? -dx : dx) > (dy < 0 ? -dy : dy)) {
                dc.drawLine(x0, y0 + o, x1, y1 + o);
            } else {
                dc.drawLine(x0 + o, y0, x1 + o, y1);
            }
            i += 1;
        }
    }

    function digit(dc as Graphics.Dc, x as Lang.Number, y as Lang.Number, w as Lang.Number,
                   h as Lang.Number, t as Lang.Number, d as Lang.Number) as Void {
        var m = MAP[d];
        var mid = y + h / 2;
        var top = y + t / 2;
        var bot = y + h - t / 2;
        var left = x + t / 2;
        var right = x + w - t / 2;
        if (m[0] == 1) { bar(dc, left, top, right, top, t); }
        if (m[1] == 1) { bar(dc, right, top, right, mid, t); }
        if (m[2] == 1) { bar(dc, right, mid, right, bot, t); }
        if (m[3] == 1) { bar(dc, left, bot, right, bot, t); }
        if (m[4] == 1) { bar(dc, left, mid, left, bot, t); }
        if (m[5] == 1) { bar(dc, left, top, left, mid, t); }
        if (m[6] == 1) { bar(dc, left, mid, right, mid, t); }
    }

    function colon(dc as Graphics.Dc, x as Lang.Number, y as Lang.Number, w as Lang.Number,
                   h as Lang.Number) as Void {
        var s = w;
        dc.fillRectangle(x, y + h / 4 - s / 2, s, s);
        dc.fillRectangle(x, y + (3 * h) / 4 - s / 2, s, s);
    }

    // width of a run of digits with a gap; `colonW` > 0 adds a colon slot after digit 2
    function runWidth(n as Lang.Number, w as Lang.Number, gap as Lang.Number,
                      colonW as Lang.Number) as Lang.Number {
        return n * w + (n - 1) * gap + colonW;
    }

    // Draw "HH:MM" at (x, y) with digit width w, height h, stroke t.
    function time(dc as Graphics.Dc, x as Lang.Number, y as Lang.Number, w as Lang.Number,
                  h as Lang.Number, t as Lang.Number, gap as Lang.Number,
                  colonW as Lang.Number, s as Lang.String) as Void {
        var cx = x;
        var i = 0;
        while (i < s.length()) {
            var ch = s.substring(i, i + 1);
            if (ch.equals(":")) {
                colon(dc, cx, y, colonW, h);
                cx += colonW + gap;
            } else {
                digit(dc, cx, y, w, h, t, ch.toNumber());
                cx += w + gap;
            }
            i += 1;
        }
    }

    // ---- icons ---------------------------------------------------------------------------
    function heart(dc as Graphics.Dc, cx as Lang.Number, cy as Lang.Number, s as Lang.Number) as Void {
        var r = s / 4;
        dc.fillCircle(cx - r, cy - (r / 2), r);
        dc.fillCircle(cx + r, cy - (r / 2), r);
        dc.fillRectangle(cx - r, cy, 2 * r, r);
        dc.fillRectangle(cx - (r / 2), cy + (r / 2), r, r);
    }

    // fillEllipse takes a CENTRE and two RADII (x, y, a, b) - not a bounding box. Passing
    // (cx - s/3, cy - s/6, cx + s/6, cy + s/2) put a 94 x 82 px ellipse over the left of the screen.
    function footprint(dc as Graphics.Dc, cx as Lang.Number, cy as Lang.Number,
                       s as Lang.Number) as Void {
        dc.fillEllipse(cx, cy + (s / 4), s / 3, s / 2);
        dc.fillCircle(cx + (s / 3), cy - (s / 3), s / 8);
        dc.fillCircle(cx + (s / 2), cy - (s / 6), s / 10);
    }

    function sun(dc as Graphics.Dc, cx as Lang.Number, cy as Lang.Number, r as Lang.Number) as Void {
        dc.fillCircle(cx, cy, r);
        var k = 0;
        while (k < 8) {
            var a = (k * 45 * 3.14159265) / 180.0;
            var x0 = cx + (Math.round(Math.cos(a) * (r + 3))) as Lang.Number;
            var y0 = cy + (Math.round(Math.sin(a) * (r + 3))) as Lang.Number;
            var x1 = cx + (Math.round(Math.cos(a) * (r + 7))) as Lang.Number;
            var y1 = cy + (Math.round(Math.sin(a) * (r + 7))) as Lang.Number;
            dc.drawLine(x0, y0, x1, y1);
            k += 1;
        }
    }

    function envelope(dc as Graphics.Dc, x as Lang.Number, y as Lang.Number, w as Lang.Number,
                      h as Lang.Number) as Void {
        dc.drawRectangle(x, y, w, h);
        dc.drawLine(x, y, x + w / 2, y + h / 2);
        dc.drawLine(x + w, y, x + w / 2, y + h / 2);
    }

    function battery(dc as Graphics.Dc, x as Lang.Number, y as Lang.Number, w as Lang.Number,
                     h as Lang.Number, pct as Lang.Number) as Void {
        dc.drawRectangle(x, y, w, h);
        dc.fillRectangle(x + w, y + h / 4, 3, h / 2);
        var fill = (w - 6) * pct / 100;
        if (fill > 0) { dc.fillRectangle(x + 3, y + 3, fill, h - 6); }
    }

    // A row of `n` cells, `lit` of them filled. Used for the zone band and the stress level.
    function cells(dc as Graphics.Dc, x as Lang.Number, y as Lang.Number, n as Lang.Number,
                   cellW as Lang.Number, h as Lang.Number, gap as Lang.Number,
                   lit as Lang.Number) as Void {
        var i = 0;
        while (i < n) {
            var cx = x + i * (cellW + gap);
            if (i < lit) {
                dc.fillRectangle(cx, y, cellW, h);
            } else {
                dc.drawRectangle(cx, y, cellW, h);
            }
            i += 1;
        }
    }

    // Stress gauge: `n` segments on a half circle that opens upward, `lit` of them drawn solid and
    // the rest as faint ticks. Angles are millimetres of the same 0..180 sweep the mock used.
    // Arc gauge: `n` segments along a dome. Each segment is drawn as a short POLYLINE so the band
    // follows the curve instead of cutting across it as a chord, and the segments meet with a thin
    // divider - the wide curved sections of the template.
    // A solid gauge: one continuous dome, with a dot travelling along it for the current value.
    // A solid gauge: a band swept from radial spokes, then a dot that travels along it.
    // A solid gauge: the band is stamped from overlapping discs, which cannot leave gaps the way
    // joined line segments can. A larger disc marks the value.
    function gauge(dc as Graphics.Dc, cx as Lang.Number, cy as Lang.Number, r as Lang.Number,
                   t as Lang.Number, pct as Lang.Number) as Void {
        var i = 0;
        while (i <= 180) {
            var a = (180.0 + i) * 3.14159265 / 180.0;
            dc.fillCircle(cx + (Math.cos(a) * r).toNumber(),
                          cy + (Math.sin(a) * r).toNumber(), (t / 2) + 1);
            i += 1;
        }
        var p = pct;
        if (p < 0) { p = 0; }
        if (p > 100) { p = 100; }
        var am = (180.0 + 1.8 * p) * 3.14159265 / 180.0;
        var mx = cx + (Math.cos(am) * r).toNumber();
        var my = cy + (Math.sin(am) * r).toNumber();
        dc.fillCircle(mx, my, (t / 2) + 5);   // keep the marker the size that was approved
    }

    // ---- atompunk chrome fittings ----------------------------------------------------------
    // Chrome is faked with three bands: a bright band across the top third, the body, a shadow
    // band at the foot. Two extra fills per fitting is cheaper than a gradient and reads as metal
    // at this size.
    function metal(dc as Graphics.Dc, x as Lang.Number, y as Lang.Number, w as Lang.Number,
                   h as Lang.Number, r as Lang.Number) as Void {
        dc.setColor(Layout.AP_CHROME_M, Graphics.COLOR_TRANSPARENT);
        dc.fillRoundedRectangle(x, y, w, h, r);
        // upper roll-off, the specular line, then the shadow at the foot: three bands plus a
        // highlight line is what stops the fitting reading as flat grey
        dc.setColor(Layout.AP_CHROME_L, Graphics.COLOR_TRANSPARENT);
        dc.fillRoundedRectangle(x + 1, y + 1, w - 2, (h * 2) / 5, r);
        dc.setColor(Layout.AP_CHROME_X, Graphics.COLOR_TRANSPARENT);
        dc.fillRectangle(x + 2, y + 2, w - 4, 2);
        dc.setColor(Layout.AP_CHROME_D, Graphics.COLOR_TRANSPARENT);
        dc.fillRectangle(x + 2, y + h - (h * 2) / 5 - 1, w - 4, (h * 2) / 5);
    }

    // A chrome disc with a dark rim - the fitting every icon sits in.
    function disc(dc as Graphics.Dc, cx as Lang.Number, cy as Lang.Number,
                  r as Lang.Number) as Void {
        metal(dc, cx - r, cy - r, 2 * r, 2 * r, r);
        dc.setColor(Layout.AP_CHROME_D, Graphics.COLOR_TRANSPARENT);
        dc.drawCircle(cx, cy, r);
    }

    // A "1" draws only its two right-hand bars, so in a full-width cell it leaves a hole to its
    // left and reads as a space ("21.0" -> "2 1.0", and "140" uneven). Drawing the bars centred and
    // advancing 70 % of the cell closes the hole without the glyphs colliding.
    function one(dc as Graphics.Dc, x as Lang.Number, y as Lang.Number, w as Lang.Number,
                 h as Lang.Number, t as Lang.Number) as Void {
        var mid = x + w / 2;
        bar(dc, mid, y + t / 2, mid, y + h - t / 2, t);
    }

    // A small solid triangle, up or down - the sunrise and sunset mark.
    function arrow(dc as Graphics.Dc, cx as Lang.Number, cy as Lang.Number, s as Lang.Number,
                   up as Lang.Boolean) as Void {
        if (up) {
            dc.fillPolygon([[cx, cy - s], [cx + s, cy + s], [cx - s, cy + s]]);
        } else {
            dc.fillPolygon([[cx, cy + s], [cx + s, cy - s], [cx - s, cy - s]]);
        }
    }

    function stud(dc as Graphics.Dc, cx as Lang.Number, cy as Lang.Number,
                  r as Lang.Number) as Void {
        metal(dc, cx - r, cy - r, 2 * r, 2 * r, r);
        dc.setColor(Layout.AP_CHROME_D, Graphics.COLOR_TRANSPARENT);
        dc.drawCircle(cx, cy, r);
    }

    // The battery: a chrome capsule with a terminal nub, filled left-to-right in teal.
    function capBattery(dc as Graphics.Dc, x as Lang.Number, y as Lang.Number, w as Lang.Number,
                        h as Lang.Number, pct as Lang.Number) as Void {
        metal(dc, x, y, w, h, h / 2);
        var fw = ((w - 10) * pct) / 100;
        if (fw > 0) {
            dc.setColor(Layout.AP_TEAL, Graphics.COLOR_TRANSPARENT);
            dc.fillRoundedRectangle(x + 5, y + 5, fw, h - 10, (h - 10) / 2);
        }
        dc.setColor(Layout.AP_CHROME_M, Graphics.COLOR_TRANSPARENT);
        dc.fillRoundedRectangle(x + w, y + h / 3, 7, h / 3, 2);
    }

    // The chrome pipe: a tube holding `n` capsules, the first `lit` of them glowing.
    function pipe(dc as Graphics.Dc, x as Lang.Number, y as Lang.Number, w as Lang.Number,
                  h as Lang.Number, n as Lang.Number, lit as Lang.Number) as Void {
        metal(dc, x, y, w, h, h / 2);
        var pad = 7;
        var cw = (w - 2 * pad) / n;
        var i = 0;
        while (i < n) {
            var cx = x + pad + i * cw;
            dc.setColor((i < lit) ? Layout.AP_GLOW : Layout.AP_NEUTRAL,
                        Graphics.COLOR_TRANSPARENT);
            dc.fillRoundedRectangle(cx + 3, y + 7, cw - 6, h - 14, (h - 14) / 2);
            dc.setColor(Layout.AP_CHROME_D, Graphics.COLOR_TRANSPARENT);
            dc.drawRoundedRectangle(cx + 3, y + 7, cw - 6, h - 14, (h - 14) / 2);
            // the chrome sphere joint between capsules, as the template draws it
            dc.setColor(Layout.AP_CHROME_M, Graphics.COLOR_TRANSPARENT);
            dc.fillCircle(cx + cw - 3, y + h / 2, 7);
            dc.setColor(Layout.AP_CHROME_X, Graphics.COLOR_TRANSPARENT);
            dc.fillCircle(cx + cw - 5, y + h / 2 - 2, 2);
            i += 1;
        }
    }

    // The template's star: four long THIN points, not a fat cross.
    function spark(dc as Graphics.Dc, cx as Lang.Number, cy as Lang.Number,
                   r as Lang.Number) as Void {
        var w = 2;
        dc.fillPolygon([[cx, cy - r], [cx + w, cy], [cx, cy + r], [cx - w, cy]]);
        dc.fillPolygon([[cx - r, cy], [cx, cy - w], [cx + r, cy], [cx, cy + w]]);
    }

    // The template's battery: a chrome rocket whose teal window fills with the charge.
    function rocket(dc as Graphics.Dc, x as Lang.Number, y as Lang.Number, w as Lang.Number,
                    h as Lang.Number, pct as Lang.Number) as Void {
        var cy = y + h / 2;
        dc.setColor(Layout.AP_CHROME_M, Graphics.COLOR_TRANSPARENT);
        dc.fillPolygon([[x + 28, y + 7], [x + 28, y + 19], [x + 2, y + 12]]);      // upper fin
        dc.fillPolygon([[x + 28, y + h - 7], [x + 28, y + h - 19], [x + 2, y + h - 12]]);
        metal(dc, x + 24, y + 8, w - 50, h - 16, (h - 16) / 2);
        dc.setColor(Layout.AP_CHROME_M, Graphics.COLOR_TRANSPARENT);
        dc.fillPolygon([[x + w - 28, y + 5], [x + w - 2, cy], [x + w - 28, y + h - 5]]);
        dc.setColor(Layout.AP_CHROME_X, Graphics.COLOR_TRANSPARENT);
        dc.fillPolygon([[x + w - 27, y + 8], [x + w - 8, cy - 2], [x + w - 27, cy - 2]]);
        var fw = ((w - 60) * pct) / 100;
        if (fw > 2) {
            dc.setColor(Layout.AP_GLOW, Graphics.COLOR_TRANSPARENT);
            dc.fillRoundedRectangle(x + 30, y + 13, fw, h - 26, (h - 26) / 2);
        }
    }

    // The silver flight path at the foot - a chrome tube stamped from discs.
    function pathArc(dc as Graphics.Dc, cx as Lang.Number, cy as Lang.Number, r as Lang.Number,
                     t as Lang.Number) as Void {
        var i = 0;
        while (i <= 180) {
            var a = (180.0 + i) * 3.14159265 / 180.0;
            var px = cx + (Math.cos(a) * r).toNumber();
            var py = cy + (Math.sin(a) * r).toNumber();
            dc.setColor(Layout.AP_CHROME_D, Graphics.COLOR_TRANSPARENT);
            dc.fillCircle(px, py, (t / 2) + 2);
            dc.setColor(Layout.AP_CHROME_L, Graphics.COLOR_TRANSPARENT);
            dc.fillCircle(px, py - 1, t / 2);
            i += 1;
        }
    }

    // A small rocket on the path; `frac` 0..1 runs it along the sweep, so its position IS the value.
    function flyer(dc as Graphics.Dc, cx as Lang.Number, cy as Lang.Number, r as Lang.Number,
                   frac as Lang.Float) as Void {
        var f = frac;
        if (f < 0.02) { f = 0.02; }
        if (f > 0.98) { f = 0.98; }
        var a = (180.0 + 180.0 * f) * 3.14159265 / 180.0;
        var px = cx + (Math.cos(a) * r).toNumber();
        var py = cy + (Math.sin(a) * r).toNumber();
        dc.setColor(Layout.AP_CHROME_M, Graphics.COLOR_TRANSPARENT);
        dc.fillPolygon([[px - 6, py - 8], [px + 8, py], [px - 6, py + 8]]);        // nose
        dc.fillRoundedRectangle(px - 16, py - 6, 13, 12, 6);                        // body
        dc.fillPolygon([[px - 15, py - 5], [px - 22, py - 12], [px - 9, py - 7]]);  // fins
        dc.fillPolygon([[px - 15, py + 5], [px - 22, py + 12], [px - 9, py + 7]]);
        dc.setColor(Layout.AP_CHROME_X, Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(px - 3, py - 2, 2);
    }

    // A sun half-risen over a horizon, with an arrow above (rise) or below (set).
    function sunHorizon(dc as Graphics.Dc, cx as Lang.Number, cy as Lang.Number, r as Lang.Number,
                        up as Lang.Boolean) as Void {
        var k = 0;
        while (k < 5) {
            var a = (200.0 + k * 35.0) * 3.14159265 / 180.0;
            dc.drawLine(cx + (Math.cos(a) * (r + 3)).toNumber(),
                        cy + (Math.sin(a) * (r + 3)).toNumber(),
                        cx + (Math.cos(a) * (r + 6)).toNumber(),
                        cy + (Math.sin(a) * (r + 6)).toNumber());
            k += 1;
        }
        var pts = [];
        var i = 0;
        while (i <= 12) {
            var b = (180.0 + i * 15.0) * 3.14159265 / 180.0;
            pts.add([cx + (Math.cos(b) * r).toNumber(), cy + (Math.sin(b) * r).toNumber()]);
            i += 1;
        }
        dc.fillPolygon(pts);
        dc.fillRectangle(cx - r - 4, cy, (r + 4) * 2, 3);
        arrow(dc, cx, cy - r - 6, 4, up);
    }

    // A four-point starburst, the atompunk spark. Two crossed diamonds.
    function burst(dc as Graphics.Dc, cx as Lang.Number, cy as Lang.Number,
                   r as Lang.Number) as Void {
        var w = (r / 4) + 1;
        dc.fillPolygon([[cx, cy - r], [cx + w, cy], [cx, cy + r], [cx - w, cy]]);
        dc.fillPolygon([[cx - r, cy], [cx, cy - w], [cx + r, cy], [cx, cy + w]]);
    }

    // The foot gauge: a dome stamped from overlapping discs so it is solid at any thickness. The
    // swept length up to `pct` is teal, the rest chrome, and a marker sits at the value.
    function dome(dc as Graphics.Dc, cx as Lang.Number, cy as Lang.Number, r as Lang.Number,
                  t as Lang.Number, pct as Lang.Number) as Void {
        var i = 0;
        while (i <= 180) {
            var a = (180.0 + i) * 3.14159265 / 180.0;
            var px = cx + (Math.cos(a) * r).toNumber();
            var py = cy + (Math.sin(a) * r).toNumber();
            dc.setColor(((i * 100) / 180 <= pct) ? Layout.AP_TEAL : Layout.AP_CHROME_M,
                        Graphics.COLOR_TRANSPARENT);
            dc.fillCircle(px, py, (t / 2) + 1);
            i += 1;
        }
    }
}
