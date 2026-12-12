// Christmas / winter-forest skin: the plate and the pipe/arc accents are the derived artwork, and every reading
// is drawn as glyph BITMAPS (a .fnt atlas is alpha-only, so drawText cannot carry the metal treatment).
//
// PLACEMENT IS BY BASELINE, not by ink top. A run's y is computed as BOTTOM - INK(atlas), so re-sizing an
// atlas moves its ink UP and keeps its bottom on the design's measured row - which is what "the same
// baseline as its measurements" means. Ink-top constants had to be re-derived for every size change and
// drifted each time one row was re-set.
//
// The BOTTOMs are the design text layer's own measured boxes on the 1:1 panel
// (docs/layers/text_1x.png), per element, with a descender EXCLUDED so they are BASELINES:
//   battery 34..50 | date 58..81 | clock 100..167 | HR digits 193..220 | bpm 204..224
//   steps 243..268 (the comma descends 4 px, digits end at 264) | 99.9 + km end 264
//   temperature 280..300 | sunrise and sunset 305..325
// A bottom measured WITH a descender is not a baseline: the comma in 45,678 reaches 268 while the
// digits it sits under end at 264, so aligning every row to 268 lifted the numbers 4 px.

module XLayout {
    // ink-LEFT of each run (x is unaffected by a size change, so it stays a corner)
    const CLOCK_X = 48;
    // the clock's CENTRE, from the design's own ink box (x 45..273): a 12-hour string is narrower, and
    // pinning its left edge instead would slide the face's most important row left of the plate's centre
    const CLOCK_CX = 159;
    const DATE_X  = 113;
    // the date's CENTRE, from the design's own box (x 110..205): a translated weekday is shorter than "Wed"
    // and a left-pinned row would hang off the plate's axis
    const DATE_CX = 157;
    const HR_X    = 45;
    const STEPS_X = 46;
    const DIST_X  = 195;
    const TEMP_X  = 124;
    const RISE_X  = 41;
    const SET_X   = 216;
    const BAT_X   = 253;

    // BASELINE of each row: the design's measured ink bottoms, descenders excluded
    const CLOCK_BOTTOM = 167;
    const DATE_BOTTOM  = 81;
    const HR_BOTTOM    = 220;
    const STEPS_BOTTOM = 264;
    const DIST_BOTTOM  = 264;
    const TEMP_BOTTOM  = 300;
    const RISE_BOTTOM  = 325;
    const SET_BOTTOM   = 325;
    const BAT_BOTTOM   = 50;

    // A unit's ink bottom depends on the STRING, not just the atlas: bpm carries an ascender (b) and a
    // descender (p), km carries neither, so one UNIT_INK constant cannot bottom-align all three. These
    // nudges are measured on a 1:1 capture against the design's own unit boxes (bpm 224, km 264,
    // degrees 300): they put each unit's ink bottom on that box.
    const BPM_DY = 0;    // 0, not -8: the -8 came from a measurement window that included a stray line the
                         // view itself was drawing. With that fixed the unit's baseline is its value's.
    const KM_DY  = -3;
    const DEG_DY = -3;

    // A unit sits ON its value's baseline - the SAME constant, because a 13 px unit's own descender is
    // a fraction of a pixel at this size while the design's 21 px bpm hangs 4 px below the digits. Using
    // the design's unit boxes lifted every unit 6-10 px below its number (measured on a 1:1 capture).
}
