using Toybox.WatchUi;
using Toybox.Lang;

// Tap or press handler for the substrate-cycling probe (DevData.CYCLE_BG). A watch face receives
// input through WatchUi.WatchFaceDelegate - onTap for a touch, onPress for a touch and hold - not
// through View.onKey, so the delegate is handed to the runtime as the second element of
// getInitialView(). Returning true marks the event consumed.
class LcdCycleDelegate extends WatchUi.WatchFaceDelegate {

    var _view as LcdView;

    function initialize(view as LcdView) {
        WatchFaceDelegate.initialize();
        _view = view;
    }

    function onTap(clickEvent as WatchUi.ClickEvent) as Lang.Boolean {
        _view.cycleBg();
        return true;
    }

    function onPress(clickEvent as WatchUi.ClickEvent) as Lang.Boolean {
        _view.cycleBg();
        return true;
    }
}
