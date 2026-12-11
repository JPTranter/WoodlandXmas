// Panel geometry. 320 x 360, everything measured from the approved LCD mock.
module Layout {
    const W = 320;
    const H = 360;

    // Casio-style substrate and ink, matched to reference photographs (175,178,157 / 16,16,16).
    // The panel is 16-bit RGB565 (65536 colours, SDK device reference), so a 24-bit constant is
    // quantised: red keeps 5 bits and the expansion TRUNCATES (21 * 255 / 31 = 172.7 -> 172), which
    // is why the template's 175 renders as 172. Red 175 and red 173 BOTH land on 172 - the
    // displayable reds near here are 164, 172, 180 - so the constant is written as the value the
    // panel really shows.
    //
    // 164,178,156 was chosen ON THE WRIST, from the nine-candidate grid probe (docs/HUE_PROBE.md):
    // one grid step darker in red than the 172,178,156 the face carried, green and blue unchanged.
    // Photographs could not settle this - the same patch read 57-90 degrees apart between two shots,
    // because ambient light and the glass reflection dominate - so the eye on the real panel decided.
    const BG = 0xA4B29C;   // (164,178,156) - chosen from the grid probe, exact on the panel
    const INK = 0x101010;  // (16,16,16) - on the grid, renders unchanged
    const DIM = 0x8E9082;  // (142,144,130) - renders as (140,146,132); unused

    const MARGIN = 20;
    const EDGE = 10;       // icons sit here: half the old margin, so the date gets the whitespace

    // time: Digital-7, 62 px ink with extra tracking so the clock spans the width
    const TIME_Y = 10;

    // every other number: 32 px ink (+23 % on the old 26) - the metrics read at arm's length now
    const NUM_H = 32;
    const NUM_W = 18;
    const NUM_T = 4;
    const NUM_GAP = 4;

    const DATE_Y = 103;

    // The four rows below are spread EVENLY between the clock and the arc: five equal gaps (clock to
    // date, date to HR, HR to distance, distance to zone, zone to arc). The freed sun row now shows
    // as room between the rows instead of a hole at the bottom.
    // ICON_CY is the vertical centre of the battery / mail icons; it matches the date's ink centre
    // (the date glyphs run y 104-137, centre 120), so icon and date sit on one line.
    const ICON_CY = 120;
    const HR_CY = 168;
    const WX_CY = 218;
    const ZONE_CY = 268;

    // sunrise/sunset flank the stress arc - one entry on each arm of the dome, so the bottom of the
    // screen carries the day's light instead of a row of its own. The arc arms take the width there
    // (the free shoulder each side is ~86 px), so the times sit at the ink floor and the icon rides
    // ABOVE its time rather than beside it - icon + time side by side does not fit at the floor.
    const SUN_CY = 318;        // top of the 26 px sun time (its centre lines up with the stress value)
    const SUN_NUM_H = 26;      // the spec's ink floor: these are numbers and must be read exactly
    const SUN_NUM_W = 15;
    const SUN_NUM_T = 3;
    const SUN_NUM_GAP = 3;
    const SUN_ICON_Y = 288;    // top of the icon above each time
    const SUN_L_CX = 52;       // centred in the left shoulder  (screen edge 0 .. arc edge 104)
    const SUN_R_CX = 268;      // centred in the right shoulder (arc edge 216 .. screen edge 320)

    // heart zones: a horizontal band of five large sections
    const ZONE_X = 22;
    const ZONE_CELL_W = 52;
    const ZONE_H = 16;
    const ZONE_GAP = 5;
    const ZONE_N = 5;

    // stress: one solid arc with a travelling dot, value inside
    const ARC_CX = 160;
    const ARC_CY = 356;
    const ARC_R = 52;
    const ARC_T = 6;      // 30 % thinner than 8: the band read too heavy
    const STRESS_TXT_Y = 318;

    // ================== ATOMPUNK SKIN ======================================================
    // Cream plate, dark-teal ink, chrome fittings. Colours are written as the value the RGB565
    // panel really shows (see the note on BG above).
    const AP_FRAME    = 0x24282A;  // the dark surround at the plate corners
    // (234,226,207): measured off the template, whose plate's MODE is (235,227,208) in its upper
    // band and (232,225,206) lower, median (233,225,206). At 0xEFE7D6 the build's plate was 4-6/255
    // brighter than the template's - and, because every opaque crop carries the TEMPLATE's plate as
    // its background, that gap also drew a faint rectangle around each cropped element, which reviews
    // reported as "faint horizontal lines" and "bounding-box artifacts" round after round.
    // (229,226,202) as SPECIFIED. The simulator is not colour-faithful: probed with a swatch strip, a grey
    // of v renders v..v+6 (brighter as v rises) and the shift is not per-channel - (128,128,0) renders
    // (139,132,0) while (0,128,128) renders (0,104,109), i.e. a display-profile conversion, not a gamma.
    // So the constant is solved by fixed-point iteration: specify, render, measure, adjust. This value
    // renders the template's plate (233,225,206). The template's plate also carries a vertical gradient
    // (235 at the top to 231 at the bottom) that a flat fill cannot reproduce.
    const AP_CREAM    = 0xE5E2CA;  // the bone/cream plate
    // measured off the template's own text ink: the modal colour is (8,88,96) with a weighted
    // mean of (14,89,96). 0x1C4A50 was (28,74,80) - darker and less saturated, which is why the
    // type read a touch dark against the plate.
    const AP_TEAL     = 0x0C5C64;  // (12,92,100) - all text and lit segments
    const AP_TEAL_D   = 0x123034;  // a darker teal for shading
    // The small faces render LIGHTER than the big ones: anti-aliasing thins a 22 px stroke, so the
    // ink core comes out about (10,17,14) light of the template's. Measured on the sun times:
    // template core (13,83,90) against (23,100,104) with the same ink. This is AP_TEAL offset by
    // that measured difference, used only where the face is small.
    // (3,81,89), measured: the template's clock ink reads (3,81,89) and the build's darkest was
    // (1,71,81) - the small faces' ink was 10/255 darker than the template's.
    const AP_TEAL_SMALL = 0x035159;  // (3,81,89) - the small faces' ink
    const AP_CHROME_L = 0xD2D6D8;  // chrome highlight band
    const AP_CHROME_M = 0xA0A6AA;  // chrome body
    const AP_CHROME_D = 0x606468;  // chrome shadow band
    const AP_CHROME_X = 0xF2F4F6;  // the specular line along a fitting's top edge
    const AP_GLOW     = 0xBEE8E4;  // the pale glow inside the pipe capsules
    const AP_NEUTRAL  = 0x747A7E;  // an EMPTY pipe capsule: neutral metal, never the accent colour

    const AP_INSET = 4;            // plate inset from the panel edge
    const AP_PR    = 28;           // plate corner radius, measured: the plate's first lit column is
                                   // x=28 at row 0, x=11 at row 20, 0 by row 28
    const AP_VIGNETTE = 0x000000;  // the case surround the rounded plate corners cut into. The
                                   // template's own surround reads (100,99,99) - a grey - so this is
                                   // black only because black was asked for.

    // the template's clock: ink measured on the template at x 36..299, y 17..88, so 72 px tall with
    // its ink starting at y=17. ApTime is rasterised at exactly 72 px ink and sits at 0, so AP_TIME_Y
    // is the ink top. (At 100 px ink the clock overflowed its band and touched x=0 on the left.)
    const AP_TIME_Y     = 17;
    const AP_TIME_H     = 72;   // reverted: a tighter TEXT measurement shows the build's clock glyphs at 97 px tall vs the template's 73, so 72 was right. The "275x83 vs 320x100" that made me raise it to 96 was a section-box artefact.
    // the template's clock ink is not centred on the panel: it spans x 36..299, centre 167.5, so the
    // text is nudged 8 px right of the panel centre to land where the template has it
    const AP_TIME_DX    = 8;
    const AP_TIME_W     = 50;
    const AP_TIME_T     = 9;
    const AP_TIME_GAP   = 6;
    const AP_TIME_COLON = 18;
    // tuned so the date's ink lands at y=106, matching the template's measured 106..147; ApDate's
    // ink sits 4 px above the y handed to drawText once AP_DY_DATE is subtracted
    // The date's own line. Its icon neighbours on this row are the battery rocket (y 116..168, centre
    // 142) and the mail envelope (y 122..161, centre 141.5), so the date is centred on ~141. It was
    // sitting above them.
    // Scanline measurement: the template's date ink occupies y 106..132, the build's 120..148, so
    // the date sat ~15 px low. (My earlier reasoning - "centre it on the rocket and envelope, whose
    // centres are ~141" - was wrong: the template sets the date noticeably above those centres.)
    const AP_DATE_Y     = 109;

    // rows (vertical centres)
    // The row's TEXT centre must sit on its ICONS' centre. The heart sprite spans y 169..201 (centre
    // 185) and the footprints 167..202 (centre 184.5); at CY 166 the text's centre landed at 161, which
    // is 23 px high. CY 189 puts the text on the icons.
    // Clean measurement, numbers in their OWN columns (my earlier windows used x 128..168, which is
    // where the spark is, not the 140). Template: the numbers' centre is 182.5, the heart's 194.5 -
    // the template does NOT centre them on the heart, it sets them 12 px above.
    const AP_ROW1_CY = 187;   // battery capsule | heart 140 | footprints 45678
    // Row 2's icons: the starburst spans y 203..245 (centre 224) and the weather icon 215..244 (centre
    // 229.5). At CY 216 the text's centre was 211, some 15 px high. CY 231 aligns it.
    // Template: the distance's centre 226.5, the starburst's 224 - about 2 px above, not 11 below.
    // 234, not 231: measured against the template, row 2's ink bottoms sit at y 238 (both "99.9"
    // and "21°" end there) while the build's ended at 234-235, so the whole row was 3 px high.
    const AP_ROW2_CY = 234;   // 99.9 km | sun 21
    const AP_PIPE_CY = 264;   // the chrome pipe carrying the five zone capsules
    const AP_ROW4_CY = 306;   // sunrise time | sunset time
    // the stress value: ApVal draws its ink 5 px below the line-box top and the ink is 30 px tall, so
    // y=330 put the bottom at 365 - 5 px off the panel. y=320 lands the ink at 325..355, inside the
    // plate, and still clear of the flight path (whose leftmost point is x=115).
    const AP_STRESS_Y = 320;  // the stress value, bottom-left, clear of the flight path

    // The atompunk fonts are rasterised Josefin Sans at a fixed size, so a string never scales.
    // ApVal and ApSmall draw their digit ink 5 px below the top of the line box (base 35 with a
    // 30 px digit, and base 31 with a 26 px digit); ApTime sits at 0 (base 76, 76 px digit).
    const AP_DY_AP = 5;
    const AP_ROW1_INK = 15;   // half of ApVal's 30 px ink, for centring a row

    // the chrome studs down the left edge
    const AP_STUD_X  = 14;
    const AP_STUD_R  = 6;
    const AP_STUD_Y0 = 128;
    const AP_STUD_DY = 74;

    // the extracted artwork: each asset keeps its lasso box, so it is drawn at that origin.
    // Measured by gen/sprite_sheet.py - the hand-guessed boxes were wrong 11 times out of 12,
    // the sun by 11 px. Do not nudge these by eye; re-run the lasso.
    const AP_ROCKET_X = 11;   const AP_ROCKET_Y = 116;
    const AP_HEART_X  = 25;   const AP_HEART_Y  = 169;
    const AP_SPARKA_X = 128;  const AP_SPARKA_Y = 154;
    const AP_FEET_X   = 168;  const AP_FEET_Y  = 164;   // matches the feet crop window
    const AP_MAIL_X   = 255;  const AP_MAIL_Y   = 122;
    const AP_SPARKB_X = 11;   const AP_SPARKB_Y = 203;
    // the template's own sunrise/sunset marks, cropped whole (see gen/sprite_sheet.py)
    // The mark sits ON the text baseline: in the template the mark's bottom and the time's baseline
    // are both y=308. At Y=288 mine ended at 301 with the text at 310, so 9 px high.
    // the marks are opaque crops of the template at these origins (gen/divider_art.py), sized to the
    // template's own ink: sunrise 30 px wide at x 28..57, sunset 32 px at x 194..225, both y 288..308
    const AP_RISE_X   = 24;   const AP_RISE_Y   = 285;
    const AP_SET_X    = 190;  const AP_SET_Y    = 285;
    const AP_PIPE_X   = 18;   const AP_PIPE_Y   = 246;
    const AP_FLYER_X  = 187;  const AP_FLYER_Y  = 335;
    // the pipe as a GAUGE: ap_pipe_frame draws every capsule OFF, then one ON capsule per lit zone.
    // The capsule crop starts 9 px into the frame and the pitch is 56 PANEL px (the drawables are
    // panel scale - halving this as if they were 2x was a wrong "fix" that had to be retracted).
    const AP_CAP_ON_X  = 27;
    const AP_CAP_ON_Y  = 246;
    const AP_CAP_PITCH = 56;
    const AP_ZONES     = 5;
    // the flight path is DRAWN, not cut (gen/flight_path.py): the template's arc cannot be cropped
    // because the flyer shares its columns. Geometry fitted by least-squares to the template.
    const AP_PATH_X  = 119;  const AP_PATH_Y   = 308;
    const AP_PATH_CX = 158.0;  const AP_PATH_CY  = 347;
    const AP_PATH_R  = 30.8;
    const AP_PATH_ANG = 164;   // the arc's start angle: 164 = left end, over the crown, to 360
    const AP_PATH_SPAN = 210;  // degrees of sweep, 164..374: the template's tube runs 166..358 with
                               // the right leg occluded by the rocket, and its right leg is 14 deg past
                               // the centre line - the same depth as the left
    // the thin wavy trail beside the date, extracted from the template (gen/bottom_art.py). It is a
    // separate drawable from the arc, 180 px above it, so the arc's box stays tight.
    const AP_SQUIG_X  = 148;  const AP_SQUIG_Y  = 130;
    // the trail's second segment: the S that runs from below the 140 row's starburst down to the
    // metrics row. It was missing from the build; the template carries both segments.
    const AP_SQUIG2_X = 120;  const AP_SQUIG2_Y = 183;
    const AP_FRAMES   = 16;    // the flyer's pre-rendered angles; Connect IQ cannot rotate a bitmap
    // the weather set, drawn to the template's sun: one 30x30 box at one origin, so a condition
    // change never moves anything
    // the weather icon's own box: measured on the template its ink is x 169..198, y 211..240, and
    // the sprite is 30x30, so both coordinates are the ink's origin. At y 215 it sat 4 px low.
    const AP_WX_X   = 169;
    const AP_WX_Y   = 211;
    const AP_WX_BOX = 30;
    // the regenerated sun marks, centred on the template's own marks
    const AP_RISE2_X = 24;   const AP_RISE2_Y = 280;
    const AP_SET2_X  = 189;  const AP_SET2_Y  = 280;
    // the battery: the template draws it as a chrome rocket at the far left, on the date's line.
    const AP_ROCK_X = 2;
    const AP_ROCK_Y = 106;
    const AP_ROCK_W = 121;
    const AP_ROCK_H = 54;
    // Measured off the template: the date's ink spans x 97..216, so its centre is 156.5 - the panel's
    // centre. The old value of 200 ("right of the rocket and clear of the envelope") was reasoning
    // about clearance instead of measuring, and put the date 43 px right of where the template has it.
    // Centred at 157 the date spans about 102..212: still clear of the rocket and the envelope.
    const AP_DATE_CX = 157;
    // the rocket's window, so the charge can still be shown inside the extracted artwork
    // the unfilled part of the battery window is painted a dim glass tone, not the plate colour: the
    // template's own window is fully lit, and flat cream read as "an opaque white tip" to every review
    const AP_WIN_EMPTY = 0xAEB8B4;
    // the rocket's own window: the template's teal glass is x 30..70, y 128..147. At W=55 from x=32
    // the box ran 17 px past the glass into the NOSE, so the unlit fill painted a grey square over the
    // rocket's tip.
    const AP_WIN_X = 30;   const AP_WIN_Y = 128;
    const AP_WIN_W = 41;   const AP_WIN_H = 20;
    const AP_DY_DATE = 6;     // ApDate draws its digit ink 6 px below the top of the line box

    // the foot: the drawn 180 deg flight path with its star; the flyer rides the arc, so its angle
    // along the sweep is the stress value
    const AP_STRESS_X = 30;   // the stress value, bottom-left, kept clear of the path

    // numbers keep the shipping floor
    const AP_NUM_H   = 32;
    const AP_NUM_W   = 18;
    const AP_NUM_T   = 4;
    const AP_NUM_GAP = 4;

    // Row 1 carries five things (battery, heart, HR, footprint, steps), so its numbers run one step
    // down from the 32 px default - at 32 the run did not fit and the footprint sat on "140".
    const AP_ROW1_H   = 28;
    const AP_ROW1_W   = 16;
    const AP_ROW1_T   = 4;
    const AP_ROW1_GAP = 3;

    const AP_SUN_H   = 26;    // the ink floor for the sun times
    const AP_SUN_W   = 15;
    const AP_SUN_T   = 3;
    const AP_SUN_GAP = 3;
    // ---- second extraction pass (gpt-5.6-sol-pro boxes, cropped from the template at 2x) ----
    // Every crop keeps its template box, so each is drawn at that box's own origin. The two vendors
    // agreed to 0.9 px x / 1.4 px y on these eight icons (heart identical), which is why they replace
    // the hand-boxed versions.
    const AP2_HEART_X = 25;   const AP2_HEART_Y = 168;   // 42 x 31
    const AP2_FEET_X  = 170;  const AP2_FEET_Y  = 169;   // 27 x 29
    const AP2_SUN_X   = 173;  const AP2_SUN_Y   = 213;   // 24 x 27
    const AP2_RISE_X  = 31;   const AP2_RISE_Y  = 289;   // 19 x 20
    const AP2_SET_X   = 195;  const AP2_SET_Y   = 289;   // 20 x 21
    const AP2_MAIL_X  = 251;  const AP2_MAIL_Y  = 117;   // 56 x 43, the envelope + its rocket
    const AP2_SPARKM_X = 127; const AP2_SPARKM_Y = 159;  // 35 x 33, between 140 and the footprints
    const AP2_SPARKC_X = 274; const AP2_SPARKC_Y = 79;   // 38 x 41, the star above the date

    // the gold rules between the rows, full width in the template
    const AP2_DV_CLOCKDATE_X = 1; const AP2_DV_CLOCKDATE_Y = 98;   // 274 x 8
    const AP2_DV_DATE_L_X = 1;    const AP2_DV_DATE_L_Y = 157;     // 126 x 5
    const AP2_DV_DATE_R_X = 162;  const AP2_DV_DATE_R_Y = 157;     // 157 x 5
    const AP2_DV_MET_L_X  = 1;    const AP2_DV_MET_L_Y  = 199;     // 126 x 5
    const AP2_DV_MET_R_X  = 157;  const AP2_DV_MET_R_Y  = 199;     // 162 x 5
    const AP2_DV_ZONE_X   = 1;    const AP2_DV_ZONE_Y   = 250;     // 318 x 4
    const AP2_DV_ZONE_SUN_X = 1;  const AP2_DV_ZONE_SUN_Y = 281;   // 318 x 4
    const AP2_DV_SUN_STRESS_X = 1; const AP2_DV_SUN_STRESS_Y = 312; // 318 x 5
}
