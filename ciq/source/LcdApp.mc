using Toybox.Application;
using Toybox.WatchUi;

class LcdApp extends Application.AppBase {

    function initialize() {
        AppBase.initialize();
    }

    function getInitialView() {
        var v = new XmasView();   // the Christmas skin; LcdView is the atompunk scaffold
        return [v, new XmasDelegate(v)];
    }
}
