using Toybox.Application;
using Toybox.WatchUi;

class LcdApp extends Application.AppBase {

    function initialize() {
        AppBase.initialize();
    }

    function getInitialView() {
        var v = new LcdView();
        // The cycling probe needs input; a watch face gets it through a WatchFaceDelegate, which the
        // runtime takes as the second element. The shipping build returns the view alone.
        if (DevData.CYCLE_BG) { return [v, new LcdCycleDelegate(v)]; }
        return [v];
    }
}
