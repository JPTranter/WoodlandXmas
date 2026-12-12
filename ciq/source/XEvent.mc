// Dated plates: Christmas week, New Year, and the Easter weekend.
//
// Easter is COMPUTED, not tabled. The watch has the year, and the Gregorian computus is nine lines of integer
// arithmetic, so the plate can be right in any year the device runs - a ten-year table would be wrong in 2036
// and unverifiable besides. The algorithm is the Meeus/Jones/Butcher one and was checked against the published
// Western Easter dates for 2026-2035 (5 Apr, 28 Mar, 16 Apr, 1 Apr, 21 Apr, 13 Apr, 28 Mar, 17 Apr, 9 Apr,
// 25 Mar), all ten exact.
//
// Western (Gregorian) Easter only: Orthodox Easter follows the Julian reckoning and can fall up to five weeks
// later, and a face has no way to ask which one the wearer keeps.

using Toybox.Lang;

module XEvent {
    const NONE = -1;
    const CHRISTMAS = 0;
    const NEWYEAR = 1;
    const EASTER = 2;

    //! The Easter month and day for a Gregorian year, as [month, day].
    function easter(year as Lang.Number) as Lang.Array {
        var a = year % 19;
        var b = year / 100;
        var c = year % 100;
        var d = b / 4;
        var e = b % 4;
        var f = (b + 8) / 25;
        var g = (b - f + 1) / 3;
        var h = (19 * a + b - d - g + 15) % 30;
        var i = c / 4;
        var k = c % 4;
        var l = (32 + 2 * e + 2 * i - h - k) % 7;
        var m = (a + 11 * h + 22 * l) / 451;
        var month = (h + l - 7 * m + 114) / 31;
        var day = ((h + l - 7 * m + 114) % 31) + 1;
        return [month, day];
    }

    //! Which dated plate a calendar day wears, or NONE. Christmas week wins over New Year, which wins over Easter;
    //! they cannot in fact collide, and the order is written down so a future edit keeps it that way.
    function forDate(year as Lang.Number, month as Lang.Number, day as Lang.Number) as Lang.Number {
        if (month == 12 && day >= 24 && day <= 26) {
            return CHRISTMAS;
        }
        if ((month == 12 && day == 31) || (month == 1 && day == 1)) {
            return NEWYEAR;
        }
        var e = easter(year);
        var doy = XData.dayOfYear(year, month, day);
        var eoy = XData.dayOfYear(year, e[0] as Lang.Number, e[1] as Lang.Number);
        if (doy >= eoy - 2 && doy <= eoy + 1) {
            return EASTER;          // Good Friday, Saturday, Easter Sunday, Easter Monday
        }
        return NONE;
    }

    //! The dated plate for a calendar day, honouring the fixture override (-1 = derive it).
    function current(year as Lang.Number, month as Lang.Number, day as Lang.Number) as Lang.Number {
        var forced = DevData.EVENT;
        if (forced >= 0 && forced <= 2) {
            return forced;
        }
        return forDate(year, month, day);
    }
}
