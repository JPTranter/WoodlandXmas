// On-device settings: the plate, chosen on the watch itself from the system Watch Face menu.
//
// A watch face's main view cannot take input and cannot push views, which is why the tap/hold cycling this
// replaces lived in a WatchFaceDelegate and was reached by any side-button press. AppBase.getSettingsView()
// is the sanctioned on-watch UI: the system adds a configuration entry to the Watch Face menu (on API 3.2+
// devices it appears as "Customize") and calls this for the view to show.
//
// The choice is written to Application.Properties, the SAME store the phone's settings.xml list edits, so
// there is one value, readable by the face with Properties.getValue("Plate"), and no storage format of our
// own. Writing a Property here does NOT raise AppBase.onSettingsChanged() - that is for phone pushes only -
// so the face re-reads the Property on its minute tick (XmasView.repick).

using Toybox.Application;
using Toybox.Lang;
using Toybox.WatchUi;

class XSettingsDelegate extends WatchUi.Menu2InputDelegate {

    function initialize() {
        Menu2InputDelegate.initialize();
    }

    //! A chosen plate is written to the Property; the system closes the settings flow on the pop.
    function onSelect(item as WatchUi.MenuItem) as Void {
        Application.Properties.setValue("Plate", item.getId() as Lang.Number);
        WatchUi.popView(WatchUi.SLIDE_RIGHT);
    }
}

module XSettings {
    const PLATE_AUTO = 0;
    const PLATE_MAX = 9;          // 1..9 = plate index + 1, the stable plateFor() order in XmasView

    //! The Plate property as the face reads it: 0 = Auto (the date decides), 1..9 = a fixed plate.
    function plateOption() as Lang.Number {
        var v = Application.Properties.getValue("Plate");
        if (v == null) {
            return PLATE_AUTO;
        }
        var n = v as Lang.Number;
        return (n >= 1 && n <= PLATE_MAX) ? n : PLATE_AUTO;
    }

    //! The plate the wearer chose as a plateFor() index, or -1 for Auto.
    function plateIndex() as Lang.Number {
        var o = plateOption();
        return (o >= 1) ? o - 1 : -1;
    }

    //! The on-watch menu. Same order and wording as the phone list, from the same Rez.Strings entries.
    function view() as Lang.Array {
        var ids = [Rez.Strings.PlateAuto, Rez.Strings.PlateBase, Rez.Strings.PlateSpring,
                   Rez.Strings.PlateAutumn, Rez.Strings.PlateWinter, Rez.Strings.PlateChristmas,
                   Rez.Strings.PlateNewYear, Rez.Strings.PlateEaster, Rez.Strings.PlateChristmasSouth,
                   Rez.Strings.PlateNewYearSouth];
        var current = plateOption();
        var menu = new WatchUi.Menu2({ :title => WatchUi.loadResource(Rez.Strings.PlateTitle) as Lang.String });
        for (var i = 0; i < ids.size(); i++) {
            var sub = (i == current) ? (WatchUi.loadResource(Rez.Strings.Current) as Lang.String) : null;
            menu.addItem(new WatchUi.MenuItem(WatchUi.loadResource(ids[i]) as Lang.String, sub, i, null));
        }
        return [menu, new XSettingsDelegate()];
    }
}
