// Christmas / winter-forest skin: the plate and the pipe/arc accents are the derived artwork, and every reading
// is drawn as glyph BITMAPS (a .fnt atlas is alpha-only, so drawText cannot carry the metal treatment).
//
// Positions are the design's own ink-top-left corners, measured on the 1:1 panel (docs/SPEC.md); the sizes are
// the design's ratio of panel height. Re-set them here, never in the artwork.

module XLayout {
    // ink-top-left of each run, panel px
    const CLOCK_X = 48;   const CLOCK_Y = 101;
    const DATE_X  = 113;  const DATE_Y  = 59;
    const HR_X    = 45;   const HR_Y    = 193;
    const BPM_X   = 107;  const BPM_Y   = 209;   // 13 px unit, bottom-aligned to the digits at 218/222
    const STEPS_X = 46;   const STEPS_Y = 244;
    const DIST_X  = 195;  const DIST_Y  = 244;
    const KM_X    = 252;  const KM_Y    = 249;   // 13 px unit, bottom on the design's 262
    const TEMP_X  = 124;  const TEMP_Y  = 281;
    const DEG_X   = 172;  const DEG_Y   = 285;   // 13 px unit, bottom on the design's 298
    const RISE_X  = 41;   const RISE_Y  = 306;
    const SET_X   = 216;  const SET_Y   = 306;
    const BAT_X   = 253;  const BAT_Y   = 31;    // 17 px, bottom on the design's 48
}
