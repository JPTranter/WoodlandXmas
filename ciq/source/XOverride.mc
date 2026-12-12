// A plate the wearer pinned by touching the face, and the seven days it survives.
//
// The face chooses its plate from the date (XEvent, then XSeason). A tap overrides that choice: the plate the
// wearer picked is stored with the day it was picked, and it holds for SEVEN DAYS - after that the face
// returns to the date's own choice on its own, with no second gesture and nothing to remember.
//
// Persistence is Application.Storage: values are limited to 32 KB each and Number is a legal value type, so two
// keys are enough - the plate index and the day it was set. The expiry is re-checked on every minute tick, not
// only at startup, so a face that is never taken off the wrist still reverts on day eight.

using Toybox.Application.Storage;
using Toybox.Lang;
using Toybox.Time;

module XOverride {
    const KEY_PLATE = "pinPlate";
    const KEY_DAY = "pinDay";
    const DAYS = 7;
    const NONE = -1;

    //! Days since 1970 for a moment, so the comparison is integer arithmetic and needs no calendar maths.
    function dayNumber(moment as Lang.Number) as Lang.Number {
        return moment / 86400;
    }

    //! True when the pin has expired. `age` is supplied by a fixture when one is set.
    function expired(day as Lang.Number, today as Lang.Number) as Lang.Boolean {
        var age = DevData.PIN_AGE >= 0 ? DevData.PIN_AGE : (today - day);
        return age >= DAYS || age < 0;        // a stamp in the future is junk, not a pin
    }

    //! The pinned plate index, or NONE when there is none or it has expired. Clears an expired pin.
    function pinned() as Lang.Number {
        var p = Storage.getValue(KEY_PLATE);
        var d = Storage.getValue(KEY_DAY);
        if (p == null || d == null) {
            return NONE;
        }
        var plate = p as Lang.Number;
        var today = dayNumber(Time.now().value());
        if (expired(d as Lang.Number, today)) {
            Storage.deleteValue(KEY_PLATE);
            Storage.deleteValue(KEY_DAY);
            return NONE;
        }
        return plate;
    }

    //! Store a pin starting today. NONE clears it, which is how "back to the date" is reachable by cycling.
    function pin(plate as Lang.Number) as Void {
        if (plate == NONE) {
            Storage.deleteValue(KEY_PLATE);
            Storage.deleteValue(KEY_DAY);
            return;
        }
        Storage.setValue(KEY_PLATE, plate);
        Storage.setValue(KEY_DAY, dayNumber(Time.now().value()));
    }

    //! The next plate in the cycle, wrapping through NONE so the wearer can cancel a pin without waiting.
    function next(plate as Lang.Number, count as Lang.Number) as Lang.Number {
        if (plate == NONE) {
            return 0;
        }
        if (plate >= count - 1) {
            return NONE;
        }
        return plate + 1;
    }
}
