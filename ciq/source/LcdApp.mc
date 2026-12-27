using Toybox.Application;
using Toybox.WatchUi;

class LcdApp extends Application.AppBase {

    function initialize() {
        AppBase.initialize();
    }

    //! The face. No input delegate: a plate is chosen in the watch's own settings menu (getSettingsView),
    //! not by a gesture on the face - the old tap/hold and side-button cycling is gone.
    function getInitialView() {
        return [new XmasView()];
    }

    //! On-device settings: shown by the system in the Watch Face menu (API 3.2+, "Customize" on the watch).
    //! Without this override the face has no configuration entry on the wrist at all.
    function getSettingsView() {
        return XSettings.view();
    }

    //! A phone-side settings change (Garmin Connect / Express) - re-read the Property on the next redraw.
    function onSettingsChanged() as Void {
        WatchUi.requestUpdate();
    }
}
