// DEVELOPMENT VALUES - never ship with PREVIEW true.
//
// The display elements are being checked before the sensors are wired: battery 80 %, heart zone 3 of
// 5, stress 80 %. `ciq/make.py build` refuses to produce a release build while PREVIEW is true.
module DevData {
    const PREVIEW = false;
    const PROBE = false;      // temporary: fill the screen red to measure its exact rect
    // Temporary: draw the REAL face with the substrate cycling through ProbeData.HUES on a tap and
    // the index in the bottom right, so a colour can be chosen on the wrist. Never ship true.
    const CYCLE_BG = false;

    const TIME = "12:34";
    const MERIDIEM = "";      // "am" / "pm" in a 12-hour profile; empty for 24-hour
    const DATE = "Wed 15";    // the donor view (LcdView) still reads this; XmasView uses LANG/DOW/DAY
    const LANG = "eng";       // which weekday table the fixture date uses (see ciq/source/XDays.mc)
    const YEAR = 2026;        // the fixture calendar date, used only while PREVIEW is true
    const MONTH = 12;
    const DOW = 4;            // 1 = Sunday
    const DAY = 15;
    const HR = 120;
    const STEPS = 12345;
    const DIST = 1234000;    // centimetres: 9990000 -> 99.9 km (ActivityMonitor distance is in cm)
    const ZONE = 3;
    const BATTERY = 55;
    const STRESS = 50;       // 0-100
    const SUNRISE = "06:12";
    const SUNSET = "18:47";
    const WEATHER = 150;     // tenths of a degree: 210 -> 21.0
    const HAS_WEATHER = true; // false draws nothing in the temperature row
    const FAHRENHEIT = false; // true labels the value °F (the value is already converted)
    const IMPERIAL = false;   // true converts the distance to miles and labels it "mi"
    const UNREAD = true;
    // Which plate a fixture wears: -1 derives it from the date (see XSeason), 0..3 forces spring..winter.
    const SEASON = -1;
    // Fixture: pretend a pin was set this many days ago, to reach the seven-day expiry (-1 = real age).
    const PIN_AGE = -1;
    // The dated plate to force: -1 derives it from the date (see XEvent), 0 Christmas, 1 New Year, 2 Easter.
    const EVENT = -1;
    // Draws the runtime memory figures over the plate, for measuring what the atlas costs. Development only.
    const MEMPROBE = false;
}
