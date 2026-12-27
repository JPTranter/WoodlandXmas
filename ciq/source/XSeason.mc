// Which plate the face wears today.
//
// The four plates are the same carving in four seasons; only one is ever loaded. The choice is the date plus
// the hemisphere, because the SAME month is a different season either side of the equator - a December
// wrist in Sydney is mid-summer, and the plate must not be snow.
//
// A face gets no hemisphere from the device. `Position.getInfo()` is the only source (the Positioning
// permission the sun rows already need); without a fix the face assumes NORTHERN, which is the larger
// population and keeps a face with no location from flipping on a stale one. The Venu Sq 2 has no GPS of
// its own, so a watch that never gets a phone fix stays northern - hence the Hemisphere setting
// (0 Auto, 1 Northern, 2 Southern) which overrides the position when the wearer sets it.

using Toybox.Application;
using Toybox.Lang;
using Toybox.Position;

module XSeason {
    const SPRING = 0;
    const SUMMER = 1;
    const AUTUMN = 2;
    const WINTER = 3;

    const HEMI_AUTO = 0;
    const HEMI_NORTH = 1;
    const HEMI_SOUTH = 2;

    //! Northern seasons by month: Mar-May spring, Jun-Aug summer, Sep-Nov autumn, Dec-Feb winter.
    function forMonth(month as Lang.Number, southern as Lang.Boolean) as Lang.Number {
        var m = month;
        if (southern) {
            m = (m + 5) % 12 + 1;   // shift six months: December becomes June
        }
        if (m >= 3 && m <= 5) { return SPRING; }
        if (m >= 6 && m <= 8) { return SUMMER; }
        if (m >= 9 && m <= 11) { return AUTUMN; }
        return WINTER;
    }

    //! True when the watch reports a position south of the equator. A zeroed or missing fix is northern.
    //! The Hemisphere setting wins over the position when the wearer set it.
    function isSouthern() as Lang.Boolean {
        var h = Application.Properties.getValue("Hemisphere");
        if (h != null) {
            var v = h as Lang.Number;
            if (v == HEMI_SOUTH) {
                return true;
            }
            if (v == HEMI_NORTH) {
                return false;
            }
        }
        try {
            var pi = Position.getInfo();
            if (pi == null || pi.position == null) {
                return false;
            }
            var lat = pi.position.toDegrees()[0].toFloat();
            return lat < 0.0;
        } catch (e) {
            return false;
        }
    }

    //! The season for a month, honouring the fixture override when one is set (-1 = derive it).
    function current(month as Lang.Number) as Lang.Number {
        var forced = DevData.SEASON;
        if (forced >= 0 && forced <= 3) {
            return forced;
        }
        return forMonth(month, isSouthern());
    }
}
