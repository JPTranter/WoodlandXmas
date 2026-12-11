// DEVELOPMENT VALUES - never ship with PREVIEW true.
//
// The display elements are being checked before the sensors are wired: battery 80 %, heart zone 3 of
// 5, stress 80 %. `ciq/make.py build` refuses to produce a release build while PREVIEW is true.
module DevData {
    const PREVIEW = true;
    const PROBE = false;      // temporary: fill the screen red to measure its exact rect
    // Temporary: draw the REAL face with the substrate cycling through ProbeData.HUES on a tap and
    // the index in the bottom right, so a colour can be chosen on the wrist. Never ship true.
    const CYCLE_BG = false;

    const TIME = "23:59";
    const DATE = "Wed 31";
    const HR = 140;
    const STEPS = 45678;
    const DIST = 9990000;    // centimetres: 9990000 -> 99.9 km (ActivityMonitor distance is in cm)
    const ZONE = 3;
    const BATTERY = 80;
    const STRESS = 80;       // 0-100
    const SUNRISE = "06:12";
    const SUNSET = "18:47";
    const WEATHER = 210;     // tenths of a degree: 210 -> 21.0
    const UNREAD = true;
}
