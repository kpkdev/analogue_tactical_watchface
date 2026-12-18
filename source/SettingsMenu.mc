// On-watch settings for the artwork-driven Analogue Tactical face.

import Toybox.Application;
import Toybox.WatchUi;
import Toybox.Lang;

const SEC_MODE_OFF = 0;
const SEC_MODE_ON = 1;
const SEC_MODE_GESTURE = 2;

// Read the stored numeric mode.  Older installs stored a boolean in the same
// property; those values map to On/Off for a clean upgrade.
function secondHandMode() as Number {
    try {
        var v = Application.Properties.getValue("sec");
        if (v == null) {
            return SEC_MODE_ON;
        }
        if (v instanceof Lang.Boolean) {
            return (v as Lang.Boolean) ? SEC_MODE_ON : SEC_MODE_OFF;
        }
        if (v instanceof Lang.Number) {
            var n = v as Number;
            if (n == SEC_MODE_OFF) {
                return SEC_MODE_OFF;
            }
            if (n == SEC_MODE_GESTURE) {
                return SEC_MODE_GESTURE;
            }
            return SEC_MODE_ON;
        }
        if (v instanceof Lang.String) {
            var s = (v as String).toLower();
            if (s.equals("off") or s.equals("0")) {
                return SEC_MODE_OFF;
            }
            if (s.equals("gesture") or s.equals("on gesture") or s.equals("2")) {
                return SEC_MODE_GESTURE;
            }
            return SEC_MODE_ON;
        }
    } catch (ex instanceof Lang.Exception) {
    }
    return SEC_MODE_ON;
}

function secondHandModeName(mode as Number) as String {
    if (mode == SEC_MODE_OFF) {
        return "Off";
    }
    if (mode == SEC_MODE_GESTURE) {
        return "On gesture";
    }
    return "On";
}

class SettingsMenu {

    static function topMenu() as WatchUi.Menu2 {
        var menu = new WatchUi.Menu2({:title => Rez.Strings.SettingsTitle});
        menu.addItem(new WatchUi.MenuItem(
            Rez.Strings.SecondHandTitle,
            secondHandModeName(secondHandMode()),
            1, null));
        return menu;
    }

    static function secondHandMenu() as WatchUi.Menu2 {
        var menu = new WatchUi.Menu2({:title => Rez.Strings.SecondHandTitle});
        menu.addItem(new WatchUi.MenuItem(
            Rez.Strings.SecondHandOn, null, SEC_MODE_ON, null));
        menu.addItem(new WatchUi.MenuItem(
            Rez.Strings.SecondHandOff, null, SEC_MODE_OFF, null));
        menu.addItem(new WatchUi.MenuItem(
            Rez.Strings.SecondHandOnGesture, null, SEC_MODE_GESTURE, null));
        return menu;
    }

}

class SettingsTopDelegate extends WatchUi.Menu2InputDelegate {

    private var _item = null;

    function initialize() {
        Menu2InputDelegate.initialize();
    }

    function onSelect(menuItem as WatchUi.MenuItem) as Void {
        _item = menuItem;
        WatchUi.pushView(SettingsMenu.secondHandMenu(),
                         new SecondHandModeDelegate(self),
                         WatchUi.SLIDE_LEFT);
    }

    function refreshSecondHandItem() as Void {
        if (_item != null) {
            _item.setSubLabel(secondHandModeName(secondHandMode()));
        }
    }

}

class SecondHandModeDelegate extends WatchUi.Menu2InputDelegate {

    private var _parent;

    function initialize(parent) {
        Menu2InputDelegate.initialize();
        _parent = parent;
    }

    function onSelect(menuItem as WatchUi.MenuItem) as Void {
        var id = menuItem.getId();
        if (id instanceof Lang.Number) {
            try {
                Application.Properties.setValue("sec", id as Number);
            } catch (ex instanceof Lang.Exception) {
            }
        }
        getApp().onSettingsChanged();
        WatchUi.popView(WatchUi.SLIDE_RIGHT);
        if (_parent != null) {
            _parent.refreshSecondHandItem();
        }
        WatchUi.requestUpdate();
    }

}
