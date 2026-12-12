// Touch on the face: a one-second press pins the next plate for seven days.
//
// What the API offers a face is `WatchUi.WatchFaceDelegate`, and it exposes exactly two input hooks - `onTap`
// and `onPress`. There is no `onHold`: a hold is not a separate callback for a watch face.
//
// What the DEVICE does was measured with synthetic presses on the simulator: a short tap (0.08 s) and a 0.5 s
// press changed nothing, while 1.0 s and 1.4 s presses advanced the plate. The system swallows a brief touch
// and delivers a knuckle-length one as a click, so the gesture the wearer uses is "touch and hold for about a
// second" - and it arrives here as `onTap`.
//
// The pin is cheap to undo on purpose: it expires after seven days on its own, and the cycle passes through
// AUTO, so a wearer who dislikes the choice needs one more press rather than a reset.

using Toybox.WatchUi;
using Toybox.Lang;

class XmasDelegate extends WatchUi.WatchFaceDelegate {

    hidden var mView;

    function initialize(view) {
        WatchFaceDelegate.initialize();
        mView = view;
    }

    //! A tap on the face advances the pin. Return true so the system keeps the event for the face.
    function onTap(clickEvent as WatchUi.ClickEvent) as Lang.Boolean {
        mView.cycle();
        return true;
    }

    //! The side button does the same thing, so the face is usable with a glove or a wet screen.
    function onPress(clickEvent as WatchUi.ClickEvent) as Lang.Boolean {
        mView.cycle();
        return true;
    }
}
