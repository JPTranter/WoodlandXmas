// The face's data path: one place that turns the watch's state into the twelve readings.
//
// Ported from the source face (LcdView.readValues) so the two faces cannot disagree about what a reading
// means: distance is CENTIMETRES from ActivityMonitor, temperature is TENTHS of a degree, zone counts the
// user's HR zones. DevData.PREVIEW keeps the same shape so the simulator can render without sensors.

using Toybox.System;
using Toybox.Time;
using Toybox.Time.Gregorian;
using Toybox.Activity;
using Toybox.ActivityMonitor;
using Toybox.UserProfile;
using Toybox.Position;
using Toybox.Weather;
using Toybox.Complications;
using Toybox.SensorHistory;
using Toybox.Math;
using Toybox.Lang;

module XData {
    var _pos as Position.Location or Null;

    function read() as Lang.Dictionary {
        if (DevData.PREVIEW) {
            return {
                "time" => DevData.TIME, "meridiem" => DevData.MERIDIEM,
                "date" => DevData.DATE, "hr" => DevData.HR,
                "steps" => DevData.STEPS, "dist" => DevData.DIST, "zone" => DevData.ZONE,
                "battery" => DevData.BATTERY, "bodyBattery" => DevData.BATTERY,
                "stress" => DevData.STRESS,
                "sunrise" => DevData.SUNRISE, "sunset" => DevData.SUNSET,
                "weather" => DevData.WEATHER, "hasWeather" => DevData.HAS_WEATHER,
                "cond" => 0, "unread" => DevData.UNREAD,
                "fahrenheit" => DevData.FAHRENHEIT, "imperial" => DevData.IMPERIAL
            };
        }
        var clock = System.getClockTime();
        var settings = System.getDeviceSettings();
        var g = Gregorian.info(Time.now(), Time.FORMAT_SHORT);

        var hrv = heartRate();

        var steps = 0;
        var dist = 0;
        var stress = 0;
        var mon = ActivityMonitor.getInfo();
        if (mon != null) {
            if (mon.steps != null) { steps = mon.steps; }
            if (mon.distance != null) { dist = mon.distance; }   // CENTIMETRES
            if (mon.stressScore != null) { stress = mon.stressScore; }
        }

        var zone = 0;
        var zones = UserProfile.getHeartRateZones(UserProfile.HR_ZONE_SPORT_GENERIC);
        if (hrv <= 0) {
            zone = 0;   // no reading: show no capsule rather than a confident "zone 1"
        } else if (zones != null && zones.size() > 1) {
            zone = 1;
            var i = 1;
            while (i < zones.size()) {
                if (hrv >= (zones[i] as Lang.Number)) { zone = i + 1; }
                i += 1;
            }
        }

        var t10 = 0;
        var cond = -1;
        var hasWeather = false;
        var con = Weather.getCurrentConditions();
        if (con != null && con.temperature != null) {
            var t = con.temperature.toFloat();
            if (settings.temperatureUnits == System.UNIT_STATUTE) {
                t = (t * 9.0 / 5.0) + 32.0;
            }
            // Round to the tenth the design shows, half away from zero: toNumber() alone truncates, which
            // draws 69.8 for 69.85 and hides a Celsius .0 behind conversion noise.
            t10 = ((t * 10.0) + ((t < 0) ? -0.5 : 0.5)).toNumber();
            hasWeather = true;
            if (con.condition != null) { cond = con.condition; }
        }

        var rise = "";
        var set = "";
        // read the position fresh every time: the system caches it, and it can arrive late
        var pos = null;
        var pi = Position.getInfo();
        if (pi != null && pi.position != null) { pos = pi.position; }
        if (pos == null) { pos = _pos; }
        if (pos != null) { _pos = pos; }

        var lat = 0.0;
        var lon = 0.0;
        var havePos = false;
        if (pos != null) {
            var deg = pos.toDegrees();
            lat = deg[0].toFloat();
            lon = deg[1].toFloat();
            // a zeroed Location means "no fix", not the Gulf of Guinea
            var alat = (lat < 0) ? -lat : lat;
            var alon = (lon < 0) ? -lon : lon;
            if (alat > 0.5 || alon > 0.5) { havePos = true; }
        }
        if (havePos) {
            var s1 = Weather.getSunrise(pos, Time.now());
            if (s1 != null) {
                var g1 = Gregorian.info(s1, Time.FORMAT_SHORT);
                rise = hhmm(g1.hour, g1.min, settings.is24Hour);
            } else {
                rise = sunTime(lat, lon, true, settings.is24Hour);
            }
            var s2 = Weather.getSunset(pos, Time.now());
            if (s2 != null) {
                var g2 = Gregorian.info(s2, Time.FORMAT_SHORT);
                set = hhmm(g2.hour, g2.min, settings.is24Hour);
            } else {
                set = sunTime(lat, lon, false, settings.is24Hour);
            }
        }

        return {
            "time" => hhmm(clock.hour, clock.min, settings.is24Hour),
            "meridiem" => settings.is24Hour ? "" : ((clock.hour < 12) ? "am" : "pm"),
            "date" => dowName(g.day_of_week) + " " + (g.day as Lang.Number).toString(),
            "hr" => hrv, "steps" => steps, "dist" => dist, "zone" => zone,
            "battery" => batteryPct(), "bodyBattery" => bodyBattery(), "stress" => stress,
            "sunrise" => rise, "sunset" => set, "weather" => t10, "hasWeather" => hasWeather,
            "cond" => cond, "unread" => hasMessage(),
            "fahrenheit" => (settings.temperatureUnits == System.UNIT_STATUTE),
            "imperial" => (settings.distanceUnits == System.UNIT_STATUTE)
        };
    }

    // One clock rule for the face row and the sun row: the device's own 12/24-hour setting decides. A
    // 12-hour time is NOT zero-padded ("3:05", not "03:05") and carries no ambiguous hour without the
    // am/pm mark the view draws beside it.
    function hhmm(h as Lang.Number, m as Lang.Number, is24 as Lang.Boolean) as Lang.String {
        if (is24) {
            return pad2(h) + ":" + pad2(m);
        }
        var h12 = h % 12;
        if (h12 == 0) { h12 = 12; }
        return h12.toString() + ":" + pad2(m);
    }

    // A watch face's reliable channel is the COMPLICATION system: the same one that carries the notification
    // count. It publishes heart rate and body battery as first-class types, so both are read from there
    // before any sensor API is tried.
    function complicationNumber(type as Complications.Type) as Lang.Number or Null {
        try {
            var c = Complications.getComplication(new Complications.Id(type));
            if (c == null || c.value == null) {
                return null;
            }
            var v = c.value;
            if (v instanceof Lang.Number) {
                return v as Lang.Number;
            }
            if (v instanceof Lang.Float) {
                return ((v as Lang.Float) + 0.5).toNumber();
            }
            if (v instanceof Lang.String) {
                var n = (v as Lang.String).toNumber();
                if (n != null) {
                    return n as Lang.Number;
                }
            }
        } catch (e) {
        }
        return null;
    }

    // The rail is BODY BATTERY in the design; the percentage text is the watch's charge. They are different
    // readings, and wiring the rail to the charge made it sit at one end whenever the watch was full.
    function bodyBattery() as Lang.Number {
        var bb = complicationNumber(Complications.COMPLICATION_TYPE_BODY_BATTERY);
        if (bb != null) {
            return bb as Lang.Number;
        }
        try {
            var it = SensorHistory.getBodyBatteryHistory(null);
            if (it != null) {
                var sample = it.next();
                if (sample != null && sample.data != null) {
                    return (sample.data as Lang.Number);
                }
            }
        } catch (e) {
        }
        return batteryPct();   // never leave the rail dead: fall back to the charge
    }

    // Live heart rate, from the two places a watch face can find it. Activity.getActivityInfo() gives null
    // when the sensor is not streaming (very common on a face between activities), which printed 0 bpm on a
    // wrist that was being worn; the history's newest sample covers that gap. Both need the Sensor and
    // SensorHistory permissions, which the manifest now declares.
    function heartRate() as Lang.Number {
        // Adopted from GarminSteampunkWatchface, which ships and had already solved this: feature-detect with
        // `has`, prefer the near-real-time activity value, and fall back to ActivityMonitor's history - the
        // documented watch-face path. INVALID_HR_SAMPLE is a sentinel, not a reading.
        if (Toybox has :Activity) {
            try {
                var act = Activity.getActivityInfo();
                if (act != null) {
                    var hr = act.currentHeartRate;
                    if (hr != null && hr > 0 && hr != ActivityMonitor.INVALID_HR_SAMPLE) {
                        return hr as Lang.Number;
                    }
                }
            } catch (e) {
            }
        }
        if (ActivityMonitor has :getHeartRateHistory) {
            try {
                var it = ActivityMonitor.getHeartRateHistory(null, true);   // true: newest first
                if (it != null) {
                    var sample = it.next();
                    if (sample != null && sample.heartRate != null
                        && sample.heartRate != ActivityMonitor.INVALID_HR_SAMPLE) {
                        return sample.heartRate as Lang.Number;
                    }
                }
            } catch (e) {
            }
        }
        var hrc = complicationNumber(Complications.COMPLICATION_TYPE_HEART_RATE);
        if (hrc != null && (hrc as Lang.Number) > 0) {
            return hrc as Lang.Number;
        }
        return 0;
    }

    // System.Stats.battery is a FLOAT on this generation of firmware, and the battery glyph atlas has no
    // decimal point: handing the float straight to toString() draws the digits, skips the dot (there is no
    // glyph) and then draws its trailing zeros - "96.000000%" reads as "96000000%". Round it, and clamp so
    // a firmware that reports above 100 or below 0 cannot draw a value the rail disagrees with.
    function batteryPct() as Lang.Number {
        var b = System.getSystemStats().battery;
        var n = 0;
        if (b instanceof Lang.Float) {
            // Math.round() came back a Float through the cast - the wrist printed 100.0000 - so add a half
            // and use Float.toNumber(), which is defined to return a Number. Truncation after +0.5 rounds
            // for every value in range.
            n = ((b as Lang.Float) + 0.5).toNumber();
        } else if (b instanceof Lang.Number) {
            n = b as Lang.Number;
        }
        if (n < 0) { n = 0; }
        if (n > 100) { n = 100; }
        return n;
    }

    // The mail mark reads the phone's NOTIFICATION COUNT: the only channel a watch face has, and only
    // when the phone publishes one. Query the type directly - walking getComplications() lists every type
    // the SYSTEM supports, not what this face receives.
    function hasMessage() as Lang.Boolean {
        try {
            var id = new Complications.Id(Complications.COMPLICATION_TYPE_NOTIFICATION_COUNT);
            var c = Complications.getComplication(id);
            if (c == null) { return false; }
            var v = c.value;
            if (v instanceof Lang.Number) { return (v as Lang.Number) > 0; }
            if (v instanceof Lang.String) {
                var n = (v as Lang.String).toNumber();
                if (n != null && (n as Lang.Number) > 0) { return true; }
            }
        } catch (e) {
            return false;
        }
        return false;
    }

    function dayOfYear(y as Lang.Number, m as Lang.Number, d as Lang.Number) as Lang.Number {
        var days = [0, 31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31];
        var leap = 0;
        if ((y % 4 == 0 && y % 100 != 0) || y % 400 == 0) { leap = 1; }
        var n = d;
        var i = 1;
        while (i < m) {
            n += days[i];
            if (i == 2) { n += leap; }
            i += 1;
        }
        return n;
    }

    // NOAA sunrise/sunset, used when the weather service has no sun times cached. Minutes are computed in
    // UTC and shifted by the watch's own offset, so no location API is needed beyond the position itself.
    function sunTime(lat as Lang.Float, lon as Lang.Float, rising as Lang.Boolean,
                     is24 as Lang.Boolean) as Lang.String {
        var g0 = Gregorian.info(Time.now(), Time.FORMAT_SHORT);
        var doy = dayOfYear(g0.year, g0.month, g0.day);
        var pi = 3.14159265;
        var rad = pi / 180.0;
        var gg = (2.0 * pi / 365.0) * (doy - 1);
        var eq = 229.18 * (0.000075 + 0.001868 * Math.cos(gg) - 0.032077 * Math.sin(gg)
                 - 0.014615 * Math.cos(2 * gg) - 0.040849 * Math.sin(2 * gg));
        var decl = 0.006918 - 0.399912 * Math.cos(gg) + 0.070257 * Math.sin(gg)
                 - 0.006758 * Math.cos(2 * gg) + 0.000907 * Math.sin(2 * gg)
                 - 0.002697 * Math.cos(3 * gg) + 0.00148 * Math.sin(3 * gg);
        var latr = lat * rad;
        var cosha = Math.cos(90.833 * rad) / (Math.cos(latr) * Math.cos(decl))
                  - Math.tan(latr) * Math.tan(decl);
        if (cosha > 1.0 || cosha < -1.0) { return ""; }
        var ha = Math.acos(cosha) / rad;
        var m = 720.0 - 4.0 * (lon + (rising ? ha : -ha)) - eq;
        var tz = System.getClockTime().timeZoneOffset;
        var mins = (m + tz / 60.0).toNumber();
        while (mins < 0) { mins += 1440; }
        mins = mins % 1440;
        return hhmm(mins / 60, mins % 60, is24);
    }

    function pad2(n as Lang.Number) as Lang.String {
        if (n < 10) { return "0" + n.toString(); }
        return n.toString();
    }

    function dowName(d as Lang.Number) as Lang.String {
        var names = ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"];
        var i = d - 1;
        if (i < 0 || i > 6) { i = 0; }
        return names[i];
    }
}
