using Toybox.WatchUi;
using Toybox.Graphics;
using Toybox.System;
using Toybox.Time;
using Toybox.Time.Gregorian;
using Toybox.Activity;
using Toybox.ActivityMonitor;
using Toybox.UserProfile;
using Toybox.Position;
using Toybox.Weather;
using Toybox.Timer;
using Toybox.Complications;
using Toybox.Math;
using Toybox.Lang;

class LcdView extends WatchUi.WatchFace {

    var _font as Graphics.FontType or Null;
    var _dots as Graphics.FontType or Null;
    var _seg7 as Graphics.FontType or Null;
    // the atompunk theme's smooth faces: the clock, the values, and the small text
    var _apTime as Graphics.FontType or Null;
    var _apDate as Graphics.FontType or Null;
    var _apVal as Graphics.FontType or Null;
    var _apSmall as Graphics.FontType or Null;
    var _apKm as Graphics.FontType or Null;    // the subscript unit
    // the template's artwork, lifted by gen/extract_assets.py
    var _apRocket as Graphics.BitmapType or Null;
    var _apHeart as Graphics.BitmapType or Null;
    var _apSparkA as Graphics.BitmapType or Null;
    var _apFeet as Graphics.BitmapType or Null;
    var _apMail as Graphics.BitmapType or Null;
    var _apSparkB as Graphics.BitmapType or Null;
    var _apRise as Graphics.BitmapType or Null;
    var _apSet as Graphics.BitmapType or Null;
    var _apPipe as Graphics.BitmapType or Null;
    var _apFlyer as Graphics.BitmapType or Null;
    // the atompunk components: the DRAWN flight path, the pipe's gauge sections, the regenerated sun
    // marks, the weather family and the flyer's pre-rendered rotation frames
    var _apPath as Graphics.BitmapType or Null;
    var _apSquiggle as Graphics.BitmapType or Null;
    var _apSquiggle2 as Graphics.BitmapType or Null;
    var _apPipeOff as Graphics.BitmapType or Null;
    var _apPipeCapOn as Graphics.BitmapType or Null;
    var _apRise2 as Graphics.BitmapType or Null;
    var _apSet2 as Graphics.BitmapType or Null;
    var _apRots as Lang.Array<Graphics.BitmapType or Null> = [];
    var _awSunny as Graphics.BitmapType or Null;
    var _awPartly as Graphics.BitmapType or Null;
    var _awCloudy as Graphics.BitmapType or Null;
    var _awRain as Graphics.BitmapType or Null;
    var _awHeavy as Graphics.BitmapType or Null;
    var _awSleet as Graphics.BitmapType or Null;
    var _awSnow as Graphics.BitmapType or Null;
    var _awStorm as Graphics.BitmapType or Null;
    var _awFog as Graphics.BitmapType or Null;
    var _awWind as Graphics.BitmapType or Null;
    var _awHail as Graphics.BitmapType or Null;
    var _awTornado as Graphics.BitmapType or Null;
    var _awDust as Graphics.BitmapType or Null;
    var _awUnknown as Graphics.BitmapType or Null;
    // second extraction pass (gpt-5.6-sol-pro boxes): better-framed icons plus the gold row rules
    var _ap2Heart as Graphics.BitmapType or Null;
    var _ap2Feet as Graphics.BitmapType or Null;
    var _ap2Sun as Graphics.BitmapType or Null;
    var _ap2Rise as Graphics.BitmapType or Null;
    var _ap2Set as Graphics.BitmapType or Null;
    var _ap2Mail as Graphics.BitmapType or Null;
    var _ap2SparkM as Graphics.BitmapType or Null;
    var _ap2SparkC as Graphics.BitmapType or Null;
    var _ap2Dvs as Lang.Array<Graphics.BitmapType or Null> = [];
    var _icBat as Graphics.BitmapType or Null;
    var _icMail as Graphics.BitmapType or Null;
    var _icHeart as Graphics.BitmapType or Null;
    var _icSun as Graphics.BitmapType or Null;
    var _icShoe as Graphics.BitmapType or Null;
    var _icSunUp as Graphics.BitmapType or Null;
    var _icSunDown as Graphics.BitmapType or Null;

    var _wxSunny as Graphics.BitmapType or Null;
    var _wxPartly as Graphics.BitmapType or Null;
    var _wxCloudy as Graphics.BitmapType or Null;
    var _wxRain as Graphics.BitmapType or Null;
    var _wxSnow as Graphics.BitmapType or Null;
    var _wxStorm as Graphics.BitmapType or Null;
    var _wxFog as Graphics.BitmapType or Null;
    var _wxWind as Graphics.BitmapType or Null;
    var _wxHail as Graphics.BitmapType or Null;
    var _wxTornado as Graphics.BitmapType or Null;
    var _wxDust as Graphics.BitmapType or Null;
    var _wxUnknown as Graphics.BitmapType or Null;

    var _pos as Position.Location or Null;
    var _timer as Timer.Timer or Null;
    var _ticks as Lang.Number = 0;
    var _cache as Lang.Dictionary or Null;

    // substrate: Layout.BG unless DevData.CYCLE_BG is on, when it follows ProbeData.HUES
    var _bg as Lang.Number = Layout.BG;
    var _bgIdx as Lang.Number = 0;

    function initialize() {
        WatchFace.initialize();
    }

    function onLayout(dc as Graphics.Dc) as Void {
        _font = WatchUi.loadResource(Rez.Fonts.LcdSmall) as Graphics.FontType;
        _dots = WatchUi.loadResource(Rez.Fonts.LcdDots) as Graphics.FontType;
        _seg7 = WatchUi.loadResource(Rez.Fonts.Lcd7Seg) as Graphics.FontType;
        _apTime = WatchUi.loadResource(Rez.Fonts.ApTime) as Graphics.FontType;
        _apDate = WatchUi.loadResource(Rez.Fonts.ApDate) as Graphics.FontType;
        _apVal = WatchUi.loadResource(Rez.Fonts.ApVal) as Graphics.FontType;
        _apSmall = WatchUi.loadResource(Rez.Fonts.ApSmall) as Graphics.FontType;
        _apKm = WatchUi.loadResource(Rez.Fonts.ApKm) as Graphics.FontType;
        _apRocket = WatchUi.loadResource(Rez.Drawables.ApRocket) as Graphics.BitmapType;
        _apHeart = WatchUi.loadResource(Rez.Drawables.ApHeart) as Graphics.BitmapType;
        _apSparkA = WatchUi.loadResource(Rez.Drawables.ApSparkA) as Graphics.BitmapType;
        _apFeet = WatchUi.loadResource(Rez.Drawables.ApFeet) as Graphics.BitmapType;
        _apMail = WatchUi.loadResource(Rez.Drawables.ApMail) as Graphics.BitmapType;
        _apSparkB = WatchUi.loadResource(Rez.Drawables.ApSparkB) as Graphics.BitmapType;
        _apRise = WatchUi.loadResource(Rez.Drawables.ApRise) as Graphics.BitmapType;
        _apSet = WatchUi.loadResource(Rez.Drawables.ApSet) as Graphics.BitmapType;
        _apPipe = WatchUi.loadResource(Rez.Drawables.ApPipe) as Graphics.BitmapType;
        _apFlyer = WatchUi.loadResource(Rez.Drawables.ApFlyer) as Graphics.BitmapType;
        _ap2Heart = WatchUi.loadResource(Rez.Drawables.Ap2Heart) as Graphics.BitmapType;
        _ap2Feet = WatchUi.loadResource(Rez.Drawables.Ap2Feet) as Graphics.BitmapType;
        _ap2Sun = WatchUi.loadResource(Rez.Drawables.Ap2Sun) as Graphics.BitmapType;
        _ap2Rise = WatchUi.loadResource(Rez.Drawables.Ap2Rise) as Graphics.BitmapType;
        _ap2Set = WatchUi.loadResource(Rez.Drawables.Ap2Set) as Graphics.BitmapType;
        _ap2Mail = WatchUi.loadResource(Rez.Drawables.Ap2Mail) as Graphics.BitmapType;
        _ap2SparkM = WatchUi.loadResource(Rez.Drawables.Ap2SparkM) as Graphics.BitmapType;
        _ap2SparkC = WatchUi.loadResource(Rez.Drawables.Ap2SparkC) as Graphics.BitmapType;
        _ap2Dvs = [
            WatchUi.loadResource(Rez.Drawables.Ap2DvClockDate) as Graphics.BitmapType,
            WatchUi.loadResource(Rez.Drawables.Ap2DvDateL) as Graphics.BitmapType,
            WatchUi.loadResource(Rez.Drawables.Ap2DvDateR) as Graphics.BitmapType,
            WatchUi.loadResource(Rez.Drawables.Ap2DvMetL) as Graphics.BitmapType,
            WatchUi.loadResource(Rez.Drawables.Ap2DvMetR) as Graphics.BitmapType,
            WatchUi.loadResource(Rez.Drawables.Ap2DvZone) as Graphics.BitmapType,
            WatchUi.loadResource(Rez.Drawables.Ap2DvZoneSun) as Graphics.BitmapType,
            WatchUi.loadResource(Rez.Drawables.Ap2DvSunStress) as Graphics.BitmapType
        ];
        _apRise2 = WatchUi.loadResource(Rez.Drawables.ApRise2) as Graphics.BitmapType;
        _apSet2 = WatchUi.loadResource(Rez.Drawables.ApSet2) as Graphics.BitmapType;
        _apPath = WatchUi.loadResource(Rez.Drawables.ApPath) as Graphics.BitmapType;
        _apSquiggle = WatchUi.loadResource(Rez.Drawables.ApSquiggle) as Graphics.BitmapType;
        _apSquiggle2 = WatchUi.loadResource(Rez.Drawables.ApSquiggle2) as Graphics.BitmapType;
        _apPipeOff = WatchUi.loadResource(Rez.Drawables.ApPipeOff) as Graphics.BitmapType;
        _apRots = [
            WatchUi.loadResource(Rez.Drawables.ApFlyerRot00) as Graphics.BitmapType,
            WatchUi.loadResource(Rez.Drawables.ApFlyerRot01) as Graphics.BitmapType,
            WatchUi.loadResource(Rez.Drawables.ApFlyerRot02) as Graphics.BitmapType,
            WatchUi.loadResource(Rez.Drawables.ApFlyerRot03) as Graphics.BitmapType,
            WatchUi.loadResource(Rez.Drawables.ApFlyerRot04) as Graphics.BitmapType,
            WatchUi.loadResource(Rez.Drawables.ApFlyerRot05) as Graphics.BitmapType,
            WatchUi.loadResource(Rez.Drawables.ApFlyerRot06) as Graphics.BitmapType,
            WatchUi.loadResource(Rez.Drawables.ApFlyerRot07) as Graphics.BitmapType,
            WatchUi.loadResource(Rez.Drawables.ApFlyerRot08) as Graphics.BitmapType,
            WatchUi.loadResource(Rez.Drawables.ApFlyerRot09) as Graphics.BitmapType,
            WatchUi.loadResource(Rez.Drawables.ApFlyerRot10) as Graphics.BitmapType,
            WatchUi.loadResource(Rez.Drawables.ApFlyerRot11) as Graphics.BitmapType,
            WatchUi.loadResource(Rez.Drawables.ApFlyerRot12) as Graphics.BitmapType,
            WatchUi.loadResource(Rez.Drawables.ApFlyerRot13) as Graphics.BitmapType,
            WatchUi.loadResource(Rez.Drawables.ApFlyerRot14) as Graphics.BitmapType,
            WatchUi.loadResource(Rez.Drawables.ApFlyerRot15) as Graphics.BitmapType
        ];
        _awSunny = WatchUi.loadResource(Rez.Drawables.ApWxSunny) as Graphics.BitmapType;
        _awPartly = WatchUi.loadResource(Rez.Drawables.ApWxPartly) as Graphics.BitmapType;
        _awCloudy = WatchUi.loadResource(Rez.Drawables.ApWxCloudy) as Graphics.BitmapType;
        _awRain = WatchUi.loadResource(Rez.Drawables.ApWxRain) as Graphics.BitmapType;
        _awHeavy = WatchUi.loadResource(Rez.Drawables.ApWxHeavyrain) as Graphics.BitmapType;
        _awSleet = WatchUi.loadResource(Rez.Drawables.ApWxSleet) as Graphics.BitmapType;
        _awSnow = WatchUi.loadResource(Rez.Drawables.ApWxSnow) as Graphics.BitmapType;
        _awStorm = WatchUi.loadResource(Rez.Drawables.ApWxStorm) as Graphics.BitmapType;
        _awFog = WatchUi.loadResource(Rez.Drawables.ApWxFog) as Graphics.BitmapType;
        _awWind = WatchUi.loadResource(Rez.Drawables.ApWxWind) as Graphics.BitmapType;
        _awHail = WatchUi.loadResource(Rez.Drawables.ApWxHail) as Graphics.BitmapType;
        _awTornado = WatchUi.loadResource(Rez.Drawables.ApWxTornado) as Graphics.BitmapType;
        _awDust = WatchUi.loadResource(Rez.Drawables.ApWxDust) as Graphics.BitmapType;
        _awUnknown = WatchUi.loadResource(Rez.Drawables.ApWxUnknown) as Graphics.BitmapType;
        _icBat = WatchUi.loadResource(Rez.Drawables.IcBattery) as Graphics.BitmapType;
        _icMail = WatchUi.loadResource(Rez.Drawables.IcMail) as Graphics.BitmapType;
        _icHeart = WatchUi.loadResource(Rez.Drawables.IcHeart) as Graphics.BitmapType;
        _icSun = WatchUi.loadResource(Rez.Drawables.IcSun) as Graphics.BitmapType;
        _icShoe = WatchUi.loadResource(Rez.Drawables.IcShoe) as Graphics.BitmapType;
        _icSunUp = WatchUi.loadResource(Rez.Drawables.IcSunUp) as Graphics.BitmapType;
        _icSunDown = WatchUi.loadResource(Rez.Drawables.IcSunDown) as Graphics.BitmapType;
        _wxSunny = WatchUi.loadResource(Rez.Drawables.IcWxSunny) as Graphics.BitmapType;
        _wxPartly = WatchUi.loadResource(Rez.Drawables.IcWxPartly) as Graphics.BitmapType;
        _wxCloudy = WatchUi.loadResource(Rez.Drawables.IcWxCloudy) as Graphics.BitmapType;
        _wxRain = WatchUi.loadResource(Rez.Drawables.IcWxRain) as Graphics.BitmapType;
        _wxSnow = WatchUi.loadResource(Rez.Drawables.IcWxSnow) as Graphics.BitmapType;
        _wxStorm = WatchUi.loadResource(Rez.Drawables.IcWxStorm) as Graphics.BitmapType;
        _wxFog = WatchUi.loadResource(Rez.Drawables.IcWxFog) as Graphics.BitmapType;
        _wxWind = WatchUi.loadResource(Rez.Drawables.IcWxWind) as Graphics.BitmapType;
        _wxHail = WatchUi.loadResource(Rez.Drawables.IcWxHail) as Graphics.BitmapType;
        _wxTornado = WatchUi.loadResource(Rez.Drawables.IcWxTornado) as Graphics.BitmapType;
        _wxDust = WatchUi.loadResource(Rez.Drawables.IcWxDust) as Graphics.BitmapType;
        _wxUnknown = WatchUi.loadResource(Rez.Drawables.IcWxUnknown) as Graphics.BitmapType;

    }

    function onShow() as Void {
        startTimer();
        var pi = Position.getInfo();
        if (pi != null && pi.position != null) {
            _pos = pi.position;
        }
        // complication subscriptions are dropped when the app stops, so re-subscribe on every show
        subscribeNotifications();
    }

    function onHide() as Void {
        stopTimer();
        unsubscribeNotifications();
    }

    // The mail mark reads the phone's NOTIFICATION COUNT, which the system publishes as a native
    // complication. Subscriptions must be re-made on show; the callback then forces a redraw.
    function subscribeNotifications() as Void {
        try {
            Complications.registerComplicationChangeCallback(self.method(:onComplicationChanged));
            Complications.subscribeToUpdates(new Complications.Id(
                Complications.COMPLICATION_TYPE_NOTIFICATION_COUNT));
        } catch (e) {
            // no notifications complication on this device: the mark stays hidden
        }
    }

    function unsubscribeNotifications() as Void {
        try {
            Complications.registerComplicationChangeCallback(null);
            Complications.unsubscribeFromUpdates(new Complications.Id(
                Complications.COMPLICATION_TYPE_NOTIFICATION_COUNT));
        } catch (e) {
        }
    }

    function onComplicationChanged(id as Complications.Id) as Void {
        WatchUi.requestUpdate();
    }

    function onEnterSleep() as Void {
        stopTimer();
    }

    function onExitSleep() as Void {
        startTimer();
        WatchUi.requestUpdate();
    }

    function startTimer() as Void {
        if (_timer == null) {
            _timer = new Timer.Timer();
        }
        _timer.start(method(:onTick), 1000, true);
    }

    function stopTimer() as Void {
        if (_timer != null) {
            _timer.stop();
        }
    }

    // 1 Hz tick. Heart rate and the clock drive an immediate redraw; steps are compared every 5 s,
    // stress and the sun times every 30 s, battery and weather every 60 s.
    function onTick() as Void {
        _ticks += 1;
        var v = readValues();
        var changed = false;
        var old = _cache;
        if (old == null) {
            changed = true;
        } else {
            if (old["time"] != v["time"] || old["hr"] != v["hr"]) { changed = true; }
            if (_ticks % 5 == 0 &&
                (old["steps"] != v["steps"] || old["dist"] != v["dist"] ||
                 old["zone"] != v["zone"])) { changed = true; }
            if (_ticks % 30 == 0 &&
                (old["stress"] != v["stress"] || old["sunrise"] != v["sunrise"] ||
                 old["sunset"] != v["sunset"])) { changed = true; }
            if (_ticks % 60 == 0 &&
                (old["battery"] != v["battery"] || old["weather"] != v["weather"])) { changed = true; }
        }
        _cache = v;
        if (changed) {
            WatchUi.requestUpdate();
        }
    }

    function onUpdate(dc as Graphics.Dc) as Void {
        if (DevData.PROBE) {
            dc.setColor(0xFF0000, 0xFF0000);
            dc.clear();
            return;
        }
        var v = readValues();
        _cache = v;

        // the case surround: the template's plate carries rounded corners over a dark surround
        // (measured on it: the plate's first lit column is x=28 at row 0, x=11 at row 20, x=0 by row
        // 28, and the surround reads (100,99,99)). Black here, as asked.
        dc.setColor(Layout.AP_VIGNETTE, Layout.AP_VIGNETTE);
        dc.clear();
        dc.setColor(Layout.AP_CREAM, Layout.AP_CREAM);
        dc.fillRoundedRectangle(0, 0, Layout.W, Layout.H, Layout.AP_PR);

        drawDividers(dc);

        // the flight-path train beside the date, lifted from the template (gen/bottom_art.py)
        if (_apSquiggle != null) {
            dc.drawBitmap(Layout.AP_SQUIG_X, Layout.AP_SQUIG_Y, _apSquiggle);
        }
        if (_apSquiggle2 != null) {
            dc.drawBitmap(Layout.AP_SQUIG2_X, Layout.AP_SQUIG2_Y, _apSquiggle2);
        }

        // the template's starbursts, lifted whole
        if (_apSparkB != null) {
            dc.drawBitmap(Layout.AP_SPARKB_X, Layout.AP_SPARKB_Y, _apSparkB);
        }
        if (_ap2SparkC != null) {
            dc.drawBitmap(Layout.AP2_SPARKC_X, Layout.AP2_SPARKC_Y, _ap2SparkC);
        }
        if (_apSparkA != null) {
            dc.drawBitmap(Layout.AP_SPARKA_X, Layout.AP_SPARKA_Y, _apSparkA);
        }

        drawTime(dc, v["time"] as Lang.String);
        drawDate(dc, v["date"] as Lang.String);
        drawBattery(dc, v["battery"] as Lang.Number);
        if (v["unread"] as Lang.Boolean) { drawMail(dc); }
        drawHeart(dc, v["hr"] as Lang.Number);
        drawSteps(dc, v["steps"] as Lang.Number);
        drawDistance(dc, v["dist"] as Lang.Number, v["imperial"] as Lang.Boolean);
        drawWeather(dc, v["weather"] as Lang.Number, v["cond"] as Lang.Number);
        drawZone(dc, v["zone"] as Lang.Number);
        drawSunTimes(dc, v["sunrise"] as Lang.String, v["sunset"] as Lang.String);
        drawStress(dc, v["stress"] as Lang.Number);
    }

    // ---- probe support -------------------------------------------------------------------
    function rgbOf(c as Lang.Array) as Lang.Number {
        return ((c[0] as Lang.Number) << 16) | ((c[1] as Lang.Number) << 8) | (c[2] as Lang.Number);
    }

    // Called by LcdCycleDelegate on a tap or a press.
    function cycleBg() as Void {
        _bgIdx = (_bgIdx + 1) % ProbeData.HUES.size();
        WatchUi.requestUpdate();
    }

    // ---- data ---------------------------------------------------------------------------
    function readValues() as Lang.Dictionary {
        if (DevData.PREVIEW) {
            return {
                "time" => DevData.TIME, "date" => DevData.DATE, "hr" => DevData.HR,
                "steps" => DevData.STEPS, "dist" => DevData.DIST, "zone" => DevData.ZONE,
                "battery" => DevData.BATTERY, "stress" => DevData.STRESS,
                "sunrise" => DevData.SUNRISE, "sunset" => DevData.SUNSET,
                "weather" => DevData.WEATHER, "cond" => 0, "unread" => DevData.UNREAD,
                "imperial" => false
            };
        }
        var clock = System.getClockTime();
        var settings = System.getDeviceSettings();
        var hh = clock.hour;
        if (!settings.is24Hour) {
            hh = hh % 12;
            if (hh == 0) { hh = 12; }
        }
        var g = Gregorian.info(Time.now(), Time.FORMAT_SHORT);
        var hrv = 0;
        var act = Activity.getActivityInfo();
        if (act != null && act.currentHeartRate != null) { hrv = act.currentHeartRate; }
        var steps = 0;
        var dist = 0;
        var stress = 0;
        var mon = ActivityMonitor.getInfo();
        if (mon != null) {
            if (mon.steps != null) { steps = mon.steps; }
            if (mon.distance != null) { dist = mon.distance; }   // metres
            if (mon.stressScore != null) { stress = mon.stressScore; }
        }
        var zone = 0;
        var zones = UserProfile.getHeartRateZones(UserProfile.HR_ZONE_SPORT_GENERIC);
        if (zones != null && zones.size() > 1) {
            zone = 1;
            var i = 1;
            while (i < zones.size()) {
                if (hrv >= (zones[i] as Lang.Number)) { zone = i + 1; }
                i += 1;
            }
        }
        var t10 = 0;
        var cond = -1;
        var con = Weather.getCurrentConditions();
        if (con != null && con.temperature != null) {
            var t = con.temperature.toFloat();
            if (settings.temperatureUnits == System.UNIT_STATUTE) {
                t = (t * 9.0 / 5.0) + 32.0;
            }
            t10 = (t * 10.0).toNumber();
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
                rise = pad2(g1.hour) + ":" + pad2(g1.min);
            } else {
                rise = sunTime(lat, lon, true);
            }
            var s2 = Weather.getSunset(pos, Time.now());
            if (s2 != null) {
                var g2 = Gregorian.info(s2, Time.FORMAT_SHORT);
                set = pad2(g2.hour) + ":" + pad2(g2.min);
            } else {
                set = sunTime(lat, lon, false);
            }
        }

        return {
            "time" => pad2(hh) + ":" + pad2(clock.min),
            "date" => dowName(g.day_of_week) + " " + (g.day as Lang.Number).toString(),
            "hr" => hrv, "steps" => steps, "dist" => dist, "zone" => zone,
            "battery" => System.getSystemStats().battery, "stress" => stress,
            "sunrise" => rise, "sunset" => set, "weather" => t10, "cond" => cond,
            "unread" => hasMessage(),
            "imperial" => (settings.distanceUnits == System.UNIT_STATUTE)
        };
    }

    // The watch face cannot read the phone's message list directly; a message complication is the
    // only channel, and only when the phone publishes one. Anything else means "unknown", so the
    // icon stays hidden.
    // The watch face cannot read the phone's message list directly. A message complication is the
    // only channel, and only when the phone publishes one; anything else means "unknown", so the
    // icon stays hidden.
    function hasMessage() as Lang.Boolean {
        // The mail mark reads the phone's NOTIFICATION COUNT, which the system publishes as a native
        // complication. The earlier version walked Complications.getComplications() - that iterator is
        // every complication the SYSTEM supports, not what this face receives - and matched shortLabel
        // against "mess"/"msg", a five-character label the notifications complication does not use. So
        // it answered false on a wrist full of messages. Query the type directly instead.
        try {
            var id = new Complications.Id(Complications.COMPLICATION_TYPE_NOTIFICATION_COUNT);
            var c = Complications.getComplication(id);
            if (c == null) {
                return false;
            }
            var v = c.value;
            if (v instanceof Lang.Number) {
                return (v as Lang.Number) > 0;
            }
            if (v instanceof Lang.String) {
                // some builds publish the count as text ("3", or "3 messages"); read the leading digits
                var str = v as Lang.String;
                var n = str.toNumber();
                if (n != null && (n as Lang.Number) > 0) {
                    return true;
                }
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

    // NOAA sunrise/sunset, used when the weather service has no sun times cached. Minutes are
    // computed in UTC and shifted by the watch's own offset, so no location API is needed beyond
    // the position itself.
    function sunTime(lat as Lang.Float, lon as Lang.Float, rising as Lang.Boolean) as Lang.String {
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
        return pad2(mins / 60) + ":" + pad2(mins % 60);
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

    // ---- drawing ------------------------------------------------------------------------
    // the clock, in the atompunk theme's smooth sans - the template is not a seven-segment face
    // the gold rules between the rows, taken from the template whole. Drawn first so every value
    // sits on top of them.
    function drawDividers(dc as Graphics.Dc) as Void {
        if (_ap2Dvs.size() == 0) { return; }
        var xs = [Layout.AP2_DV_CLOCKDATE_X, Layout.AP2_DV_DATE_L_X, Layout.AP2_DV_DATE_R_X,
                  Layout.AP2_DV_MET_L_X, Layout.AP2_DV_MET_R_X, Layout.AP2_DV_ZONE_X,
                  Layout.AP2_DV_ZONE_SUN_X, Layout.AP2_DV_SUN_STRESS_X];
        var ys = [Layout.AP2_DV_CLOCKDATE_Y, Layout.AP2_DV_DATE_L_Y, Layout.AP2_DV_DATE_R_Y,
                  Layout.AP2_DV_MET_L_Y, Layout.AP2_DV_MET_R_Y, Layout.AP2_DV_ZONE_Y,
                  Layout.AP2_DV_ZONE_SUN_Y, Layout.AP2_DV_SUN_STRESS_Y];
        for (var i = 0; i < _ap2Dvs.size(); i++) {
            var b = _ap2Dvs[i];
            if (b != null) { dc.drawBitmap(xs[i], ys[i], b); }
        }
    }

    function drawTime(dc as Graphics.Dc, s as Lang.String) as Void {
        dc.setColor(Layout.AP_TEAL_SMALL, Graphics.COLOR_TRANSPARENT);
        dc.drawText(Layout.W / 2 + Layout.AP_TIME_DX, Layout.AP_TIME_Y, _apTime, s,
                    Graphics.TEXT_JUSTIFY_CENTER);
    }

    function drawDate(dc as Graphics.Dc, s as Lang.String) as Void {
        dc.setColor(Layout.AP_TEAL_SMALL, Graphics.COLOR_TRANSPARENT);
        dc.drawText(Layout.AP_DATE_CX, Layout.AP_DATE_Y - Layout.AP_DY_DATE, _apDate, s,
                    Graphics.TEXT_JUSTIFY_CENTER);
    }

    function isNumeric(s as Lang.String) as Lang.Boolean {
        var i = 0;
        while (i < s.length()) {
            var c = s.substring(i, i + 1);
            if (!c.equals(":") && !c.equals(".") && c.toNumber() == null) {
                return false;
            }
            i += 1;
        }
        return s.length() > 0;
    }

    // Draw a run of seven-segment digits at an EXPLICIT size. drawDigits is the default-size call the
    // metric rows use; the sun entries beside the arc pass their own size, because the arc's arms
    // leave less room there than a full row has.
    function drawRun(dc as Graphics.Dc, x as Lang.Number, y as Lang.Number, s as Lang.String,
                     w as Lang.Number, h as Lang.Number, t as Lang.Number,
                     gap as Lang.Number) as Lang.Number {
        var cx = x;
        var i = 0;
        while (i < s.length()) {
            var ch = s.substring(i, i + 1);
            if (ch.equals(".")) {
                dc.fillRectangle(cx, y + h - t, t, t);
                cx += t + gap;
            } else if (ch.equals(":")) {
                dc.fillRectangle(cx, y + h / 4 - t / 2, t, t);
                dc.fillRectangle(cx, y + (3 * h) / 4 - t / 2, t, t);
                cx += t + gap;
            } else if (ch.equals("1")) {
                // a centred "1" advances less than a full cell, or it reads as a space
                Seg.one(dc, cx, y, w, h, t);
                cx += ((w * 7) / 10) + gap;
            } else {
                Seg.digit(dc, cx, y, w, h, t, ch.toNumber());
                cx += w + gap;
            }
            i += 1;
        }
        return cx - gap;
    }

    function runWidth(s as Lang.String, w as Lang.Number, t as Lang.Number,
                      gap as Lang.Number) as Lang.Number {
        var total = 0;
        var i = 0;
        while (i < s.length()) {
            var ch = s.substring(i, i + 1);
            if (ch.equals(".") || ch.equals(":")) {
                total += t + gap;
            } else if (ch.equals("1")) {
                total += ((w * 7) / 10) + gap;
            } else {
                total += w + gap;
            }
            i += 1;
        }
        return total - gap;
    }

    function drawDigits(dc as Graphics.Dc, x as Lang.Number, y as Lang.Number,
                        s as Lang.String) as Lang.Number {
        return drawRun(dc, x, y, s, Layout.AP_NUM_W, Layout.AP_NUM_H, Layout.AP_NUM_T,
                       Layout.AP_NUM_GAP);
    }

    function digitsWidth(s as Lang.String) as Lang.Number {
        return runWidth(s, Layout.AP_NUM_W, Layout.AP_NUM_T, Layout.AP_NUM_GAP);
    }

    // the template's heart: a chrome bezel with a teal heart inside. Row 1 starts right of the
    // rocket, which now sits under the date.
    function drawHeart(dc as Graphics.Dc, hr as Lang.Number) as Void {
        if (_ap2Heart != null) { dc.drawBitmap(Layout.AP2_HEART_X, Layout.AP2_HEART_Y, _ap2Heart); }
        dc.setColor(Layout.AP_TEAL_SMALL, Graphics.COLOR_TRANSPARENT);
        dc.drawText(62, Layout.AP_ROW1_CY - Layout.AP_ROW1_INK - Layout.AP_DY_AP, _apVal,
                    hr.toString(), Graphics.TEXT_JUSTIFY_LEFT);
    }

    // Row 1's numbers run at AP_ROW1_* so the battery, heart, HR, footprint and steps all fit.
    function drawRow1(dc as Graphics.Dc, x as Lang.Number, y as Lang.Number,
                      s as Lang.String) as Lang.Number {
        return drawRun(dc, x, y, s, Layout.AP_ROW1_W, Layout.AP_ROW1_H, Layout.AP_ROW1_T,
                       Layout.AP_ROW1_GAP);
    }

    function row1Width(s as Lang.String) as Lang.Number {
        return runWidth(s, Layout.AP_ROW1_W, Layout.AP_ROW1_T, Layout.AP_ROW1_GAP);
    }

    // the battery: the template's rocket, at the left on the date's line. The window is blanked from
    // the fill point rightwards, so the charge still reads without redrawing the artwork.
    function drawBattery(dc as Graphics.Dc, pct as Lang.Number) as Void {
        if (_apRocket != null) {
            dc.drawBitmap(Layout.AP_ROCKET_X, Layout.AP_ROCKET_Y, _apRocket);
        }
        // Inset by 2 px on every side: a rect the size of the window covers the window's own rim and
        // shading, which is what made the unlit part read as "an opaque white tip" pasted on.
        var fill = (Layout.AP_WIN_W * pct) / 100;
        var left = Layout.AP_WIN_W - fill - 3;
        if (fill < Layout.AP_WIN_W) {
            dc.setColor(Layout.AP_WIN_EMPTY, Graphics.COLOR_TRANSPARENT);
            dc.fillRectangle(Layout.AP_WIN_X + fill, Layout.AP_WIN_Y + 2,
                            left, Layout.AP_WIN_H - 4);
        }
    }

    // the template's envelope, lifted from the template with its chrome and its teal flap
    function drawMail(dc as Graphics.Dc) as Void {
        if (_ap2Mail != null) { dc.drawBitmap(Layout.AP2_MAIL_X, Layout.AP2_MAIL_Y, _ap2Mail); }
    }

    // the template's footprints: a pair of shoes, chrome with a teal core
    function drawSteps(dc as Graphics.Dc, steps as Lang.Number) as Void {
        if (_ap2Feet != null) { dc.drawBitmap(Layout.AP2_FEET_X, Layout.AP2_FEET_Y, _ap2Feet); }
        dc.setColor(Layout.AP_TEAL_SMALL, Graphics.COLOR_TRANSPARENT);
        // 297, not 310: the template's steps ink spans x 204..292 and the temperature 195..253, so the
        // steps sit 9 px right of the temperature. Right-justified at 310 the ink ran to 307.
        dc.drawText(297, Layout.AP_ROW1_CY - Layout.AP_ROW1_INK - Layout.AP_DY_AP,
                    _apVal, steps.toString(), Graphics.TEXT_JUSTIFY_RIGHT);
    }

    function drawDistance(dc as Graphics.Dc, cm as Lang.Number,
                          imperial as Lang.Boolean) as Void {
        // ActivityMonitor.Info.distance is in CENTIMETRES (SDK), so 10000 cm = 0.1 km.
        var tenths = imperial ? (cm * 10) / 160934 : cm / 10000;
        // A tenth of ZERO shows as a whole number, as the temperature does.
        var s = (tenths % 10) == 0 ? (tenths / 10).toString()
                                   : (tenths / 10).toString() + "." + (tenths % 10).toString();
        var y = Layout.AP_ROW2_CY - Layout.AP_ROW1_INK - Layout.AP_DY_AP;
        dc.setColor(Layout.AP_TEAL_SMALL, Graphics.COLOR_TRANSPARENT);
        // the template's starburst occupies 14..48 of this row, so the distance starts after it
        dc.drawText(52, y, _apVal, s, Graphics.TEXT_JUSTIFY_LEFT);
        var dw = dc.getTextDimensions(s, _apVal)[0];
        // The template sets km as a SUBSCRIPT: measured off it with a teal-only mask, its ink is
        // 9 px tall at y 230..238 while the digits end at 238 - BOTTOM-aligned, not top-aligned.
        // ApKm ink starts 4 px below the y handed to drawText, so y + 9 bottom-aligns a ~12 px ink with the digits.
        dc.drawText(52 + dw + 1, y + 7, _apKm, imperial ? "mi" : "km",
                    Graphics.TEXT_JUSTIFY_LEFT);
    }

    function inGroup(c as Lang.Number, g as Lang.Array) as Lang.Boolean {
        var i = 0;
        while (i < g.size()) {
            if (g[i] == c) { return true; }
            i += 1;
        }
        return false;
    }

    // Every CONDITION_* the device can report maps to one of twelve icons; nothing falls through
    // to "sunny" by accident, and an unmapped code shows the question mark.
    function wxIcon(cond as Lang.Number) as Graphics.BitmapType or Null {
        if (inGroup(cond, [Weather.CONDITION_THUNDERSTORMS,
                           Weather.CONDITION_SCATTERED_THUNDERSTORMS,
                           Weather.CONDITION_CHANCE_OF_THUNDERSTORMS])) { return _awStorm; }
        if (inGroup(cond, [Weather.CONDITION_HAIL, Weather.CONDITION_SLEET,
                           Weather.CONDITION_FREEZING_RAIN, Weather.CONDITION_ICE,
                           Weather.CONDITION_ICE_SNOW])) { return _awHail; }
        if (inGroup(cond, [Weather.CONDITION_SNOW, Weather.CONDITION_LIGHT_SNOW,
                           Weather.CONDITION_HEAVY_SNOW, Weather.CONDITION_FLURRIES,
                           Weather.CONDITION_CHANCE_OF_SNOW, Weather.CONDITION_CLOUDY_CHANCE_OF_SNOW,
                           Weather.CONDITION_WINTRY_MIX, Weather.CONDITION_RAIN_SNOW,
                           Weather.CONDITION_LIGHT_RAIN_SNOW, Weather.CONDITION_HEAVY_RAIN_SNOW,
                           Weather.CONDITION_CHANCE_OF_RAIN_SNOW,
                           Weather.CONDITION_CLOUDY_CHANCE_OF_RAIN_SNOW])) { return _awSnow; }
        if (inGroup(cond, [Weather.CONDITION_HEAVY_RAIN,
                           Weather.CONDITION_HEAVY_SHOWERS])) { return _awHeavy; }
        if (inGroup(cond, [Weather.CONDITION_RAIN, Weather.CONDITION_LIGHT_RAIN,
                           Weather.CONDITION_HEAVY_RAIN, Weather.CONDITION_SHOWERS,
                           Weather.CONDITION_LIGHT_SHOWERS, Weather.CONDITION_HEAVY_SHOWERS,
                           Weather.CONDITION_SCATTERED_SHOWERS,
                           Weather.CONDITION_CHANCE_OF_SHOWERS, Weather.CONDITION_DRIZZLE,
                           Weather.CONDITION_CLOUDY_CHANCE_OF_RAIN])) { return _awRain; }
        if (inGroup(cond, [Weather.CONDITION_FOG, Weather.CONDITION_MIST,
                           Weather.CONDITION_HAZY, Weather.CONDITION_HAZE])) { return _awFog; }
        if (inGroup(cond, [Weather.CONDITION_WINDY, Weather.CONDITION_SQUALL,
                           Weather.CONDITION_TROPICAL_STORM,
                           Weather.CONDITION_HURRICANE])) { return _awWind; }
        if (inGroup(cond, [Weather.CONDITION_DUST, Weather.CONDITION_SAND,
                           Weather.CONDITION_SANDSTORM, Weather.CONDITION_SMOKE,
                           Weather.CONDITION_VOLCANIC_ASH])) { return _awDust; }
        if (cond == Weather.CONDITION_TORNADO) { return _awTornado; }
        if (inGroup(cond, [Weather.CONDITION_UNKNOWN,
                           Weather.CONDITION_UNKNOWN_PRECIPITATION])) { return _awUnknown; }
        if (inGroup(cond, [Weather.CONDITION_PARTLY_CLOUDY, Weather.CONDITION_MOSTLY_CLOUDY,
                           Weather.CONDITION_PARTLY_CLEAR, Weather.CONDITION_MOSTLY_CLEAR,
                           Weather.CONDITION_THIN_CLOUDS])) { return _awPartly; }
        if (inGroup(cond, [Weather.CONDITION_CLOUDY])) { return _awCloudy; }
        if (inGroup(cond, [Weather.CONDITION_CLEAR, Weather.CONDITION_FAIR])) { return _awSunny; }
        return _awUnknown;
    }

    function drawWeather(dc as Graphics.Dc, t10 as Lang.Number, cond as Lang.Number) as Void {
        var cy = Layout.AP_ROW2_CY;
        var neg = t10 < 0;
        var a = neg ? -t10 : t10;
        // A tenth of ZERO shows as a whole number: "21", never "21.0". The template sets whole
        // degrees, and a trailing .0 only widens the field.
        var s = (a % 10) == 0 ? (a / 10).toString()
                              : (a / 10).toString() + "." + (a % 10).toString();
        // The degree is the FONT's own glyph, in the same string as the digits. Drawing it as a
        // dc.drawCircle ring put a 4 px radius circle wherever "198 + width + 8" happened to land: it
        // was not the font's stroke weight, it did not sit at the cap height the way the template's
        // does (7x7 at the digits' top), and the gap before it was a constant rather than the glyph's
        // own advance. ApVal carries U+00B0 (9x9, xadvance 11, yoffset 0) - top-aligned, like the
        // template's.
        var y = cy - Layout.AP_ROW1_INK - Layout.AP_DY_AP;
        dc.setColor(Layout.AP_TEAL_SMALL, Graphics.COLOR_TRANSPARENT);
        // the template's temperature ink starts at x 209 ("2" 209..225, "1" 232..236, the degree
        // 247..253); the glyphs carry ~1 px of side bearing, so the pen is at 208
        dc.drawText(208, y, _apVal, s, Graphics.TEXT_JUSTIFY_LEFT);
        // The degree is drawn as the FONT's own glyph, but at the TEMPLATE's spacing: its ink starts
        // 11 px after the "1" and ApVal's advance leaves only 4, so the field came out 6 px narrow.
        var numW = dc.getTextDimensions(s, _apVal)[0];
        dc.drawText(208 + numW + 7, y, _apVal, "\u00b0", Graphics.TEXT_JUSTIFY_LEFT);
        // the whole weather family shares one 30x30 box at one origin, so a condition change never
        // moves the icon
        var ic = wxIcon(cond);
        if (ic != null) { dc.drawBitmap(Layout.AP_WX_X, Layout.AP_WX_Y, ic); }
    }

    // Sunrise and sunset on the last row; the marks are the template's own.
    function drawSunTimes(dc as Graphics.Dc, rise as Lang.String, set as Lang.String) as Void {
        drawSunEntry(dc, true, rise);
        drawSunEntry(dc, false, set);
    }

    // One sun entry. The mark is the template's, lifted whole; the time sits to its right. With no
    // position fix the time string is empty, so only the mark is drawn - it reads "sunrise, time
    // unknown" rather than a broken value.
    function drawSunEntry(dc as Graphics.Dc, up as Lang.Boolean, s as Lang.String) as Void {
        // the template's extracted marks, not the drawn ones (draw_sunmark was a workaround for a
        // lasso setting that was dropping them)
        var icon = up ? _apRise : _apSet;
        // AP_RISE_*, NOT AP_RISE2_*: the sprite is the extracted one but it was being positioned with
        // the constants belonging to the old hand-drawn mark, so a change to AP_RISE_Y did nothing at
        // all and the mark sat at the wrong height and x.
        var ix = up ? Layout.AP_RISE_X : Layout.AP_SET_X;
        var iy = up ? Layout.AP_RISE_Y : Layout.AP_SET_Y;
        var iw = (icon != null) ? icon.getWidth() : 26;
        if (icon != null) {
            dc.drawBitmap(ix, iy, icon);
        }
        if (isNumeric(s)) {
            dc.setColor(Layout.AP_TEAL_SMALL, Graphics.COLOR_TRANSPARENT);
            dc.drawText(ix + iw + 1, Layout.AP_ROW4_CY - 13 - Layout.AP_DY_AP, _apSmall, s,
                        Graphics.TEXT_JUSTIFY_LEFT);
        }
    }

    // the zone band is the chrome pipe carrying five glowing capsules
    // The BASE is the template's own pipe, all five capsules lit, exactly as the reference has it: the
    // reference's artwork is the better one, so nothing is redrawn - only the capsules that are OFF are
    // altered, by drawing the DESATURATED version of that same capsule over them. The cyan is the only
    // thing in the artwork that says "lit", so dropping the saturation leaves every highlight, bevel and
    // rim shadow in the template's own place. (The earlier scheme composed the other way round - a
    // chrome frame with unlit interiors, then a separately keyed lit capsule per zone - which drew the
    // lit capsules slightly light, (186,249,246) against the template's (181,246,241).)
    function drawZone(dc as Graphics.Dc, zone as Lang.Number) as Void {
        if (_apPipe != null) { dc.drawBitmap(Layout.AP_PIPE_X, Layout.AP_PIPE_Y, _apPipe); }
        if (_apPipeOff != null) {
            var n = zone;
            if (n < 0) { n = 0; }
            if (n > Layout.AP_ZONES) { n = Layout.AP_ZONES; }
            var i = n;
            while (i < Layout.AP_ZONES) {
                dc.drawBitmap(Layout.AP_CAP_ON_X + i * Layout.AP_CAP_PITCH, Layout.AP_CAP_ON_Y,
                              _apPipeOff);
                i += 1;
            }
        }
    }

    // stress: the DRAWN 180 deg flight path and its star, with the small rocket riding the arc - its
    // position along the sweep IS the value
    function drawStress(dc as Graphics.Dc, stress as Lang.Number) as Void {
        if (_apPath != null) { dc.drawBitmap(Layout.AP_PATH_X, Layout.AP_PATH_Y, _apPath); }
        var f = stress.toFloat() / 100.0;
        if (f < 0.02) { f = 0.02; }
        if (f > 0.98) { f = 0.98; }
        // The flyer travels left end -> over the top -> right end, so its HEADING is the arc's
        // tangent, not the driving fraction: the two differ by the arc's start angle, which is
        // invisible at the ends and blatant over the top. Frame i points i*(360/16) deg clockwise
        // from up, so the heading in degrees divided by 22.5 picks the frame.
        var a = (Layout.AP_PATH_ANG.toFloat() + Layout.AP_PATH_SPAN.toFloat() * f) * 3.14159265 / 180.0;
        var px = Layout.AP_PATH_CX + (Math.cos(a) * Layout.AP_PATH_R).toNumber();
        var py = Layout.AP_PATH_CY + (Math.sin(a) * Layout.AP_PATH_R).toNumber();
        var fi = (Layout.AP_PATH_SPAN.toFloat() * f / 360.0 * Layout.AP_FRAMES).toNumber();
        if (fi < 0) { fi = 0; }
        if (fi >= _apRots.size()) { fi = _apRots.size() - 1; }
        var fr = _apRots[fi];
        if (fr != null) { dc.drawBitmap(px - fr.getWidth() / 2, py - fr.getHeight() / 2, fr); }
        // No stress NUMBER: the rocket's position along the arc IS the reading, as the template
        // has it. Drawing the value as well was my addition and the template carries no such mark.
    }

    function drawEnvelope(dc as Graphics.Dc) as Void {
        // the mail icon is drawn from the mock on the icon row; this keeps the onUpdate call legal
    }
}
