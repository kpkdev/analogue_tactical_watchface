// Minimal on-watch settings for the artwork-driven Analogue Tactical face.
// The design is intentionally locked to the supplied reference; only the
// second-hand toggle changes what is drawn.

import Toybox.Application;
import Toybox.WatchUi;
import Toybox.Lang;

function propBool(key as String, fallback as Lang.Boolean) as Lang.Boolean {
    try {
        var v = Application.Properties.getValue(key);
        if (v == null) {
            return fallback;
        }
        if (v instanceof Lang.Number) {
            return (v as Number) != 0;
        }
        if (v instanceof Lang.String) {
            var s = v as String;
            return !(s.equals("0") or s.equals("false") or s.equals("off"));
        }
        return v as Lang.Boolean;
    } catch (ex instanceof Lang.Exception) {
        return fallback;
    }
}

class SettingsMenu {

    static function topMenu() as WatchUi.Menu2 {
        var menu = new WatchUi.Menu2({:title => Rez.Strings.SettingsTitle});
        menu.addItem(new WatchUi.MenuItem(
            Rez.Strings.SecondHandTitle,
            propBool("sec", true) ? "On" : "Off",
            1, null));
        return menu;
    }

}

class SettingsTopDelegate extends WatchUi.Menu2InputDelegate {

    function initialize() {
        Menu2InputDelegate.initialize();
    }

    function onSelect(menuItem as WatchUi.MenuItem) as Void {
        try {
            Application.Properties.setValue("sec", !propBool("sec", true));
        } catch (ex instanceof Lang.Exception) {
        }
        WatchUi.switchToView(SettingsMenu.topMenu(), new SettingsTopDelegate(), WatchUi.SLIDE_LEFT);
        WatchUi.requestUpdate();
    }

}
