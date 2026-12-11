using Toybox.Application;
using Toybox.WatchUi;

// Entry point of the hue probe app (manifest_probe.xml). It exists only to show ProbeView.
class ProbeApp extends Application.AppBase {

    function initialize() {
        AppBase.initialize();
    }

    function getInitialView() {
        return [new ProbeView()];
    }
}
