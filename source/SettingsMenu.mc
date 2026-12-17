// On-watch settings menu for the Analogue Tactical watch face.
//
// Opened from the watch face by tap (FaceTapDelegate) or from the system
// settings editor via AppBase.getSettingsView(). Menu2-based: the top level
// lists every setting with its current value; each item opens a submenu of
// choices (or a TextPicker for the two free-text fields, falling back to a
// preset list where TextPicker is unavailable). Changes are written to
// application properties immediately and the face picks them up on its next
// update. Toggles are stored as booleans, the theme as a number and the two
// text fields as strings so the same keys work from the phone app too.

import Toybox.Application;
import Toybox.WatchUi;
import Toybox.Lang;
import Toybox.Math;

const THEME_LABELS = ["Tactical lume", "Stealth red", "Stealth green", "Arctic"];
const ONOFF_LABELS = ["On", "Off"];
const TEXT_PRESETS = ["", "STEALTH", "TACTICAL", "RECON", "NIGHT OPS"];

// ------------------------------------------------------------- property IO

// Numeric property read with range validation; garbage/stale values fall
// back to the default. Tolerates numbers stored as strings.
function propNum(key as String, fallback as Number, lo as Number, hi as Number) as Number {
    try {
        var v = Application.Properties.getValue(key);
        if (v == null) {
            return fallback;
        }
        var n = null;
        if (v instanceof Lang.Number) {
            n = v as Number;
        } else if (v instanceof Lang.String) {
            n = strToNum(v as String);
        }
        if (n == null || n < lo || n > hi) {
            return fallback;
        }
        return n;
    } catch (ex instanceof Lang.Exception) {
        return fallback;
    }
}

// Boolean property read; tolerates 0/1 numbers written by older builds.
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

// String property read with a default for missing/empty values.
function propStr(key as String, fallback as String) as String {
    try {
        var v = Application.Properties.getValue(key);
        if (v instanceof Lang.String) {
            return v as String;
        }
    } catch (ex instanceof Lang.Exception) {
    }
    return fallback;
}

function digitVal(ch as String) as Number {
    if (ch.equals("0")) { return 0; }
    if (ch.equals("1")) { return 1; }
    if (ch.equals("2")) { return 2; }
    if (ch.equals("3")) { return 3; }
    if (ch.equals("4")) { return 4; }
    if (ch.equals("5")) { return 5; }
    if (ch.equals("6")) { return 6; }
    if (ch.equals("7")) { return 7; }
    if (ch.equals("8")) { return 8; }
    if (ch.equals("9")) { return 9; }
    return -1;
}

// Plain integer parse without locale surprises; null when not a number.
function strToNum(s as String) as Number or Null {
    var neg = false;
    var i = 0;
    if (s.length() > 0 && s.substring(0, 1) == "-") {
        neg = true;
        i = 1;
    }
    var n = 0;
    var digits = 0;
    for (; i < s.length(); i++) {
        var d = digitVal(s.substring(i, i + 1));
        if (d < 0) {
            return null;
        }
        n = n * 10 + d;
        digits = digits + 1;
    }
    if (digits == 0) {
        return null;
    }
    if (neg) {
        n = -n;
    }
    return n;
}

function intToStr(n as Number) as String {
    if (n < 0) {
        return "-" + intToStr(-n);
    }
    if (n < 10) {
        return n.toString();
    }
    return intToStr(Math.floor(n / 10)) + (n - Math.floor(n / 10) * 10).toString();
}

function tzLabelStr(n as Number) as String {
    if (n == 0) {
        return "UTC";
    }
    if (n > 0) {
        return "UTC+" + intToStr(n);
    }
    return "UTC-" + intToStr(-n);
}

// ------------------------------------------------------------------- menus

class SettingsMenu {

    // Top-level menu: one entry per setting, showing its current value.
    static function topMenu() as WatchUi.Menu2 {
        var menu = new WatchUi.Menu2({:title => Rez.Strings.appName});
        menu.addItem(new WatchUi.MenuItem(Rez.Strings.themeTitle, themeLabel(), 1, null));
        menu.addItem(new WatchUi.MenuItem(Rez.Strings.ringTitle, onOffLabel(propBool("ring24", true)), 2, null));
        menu.addItem(new WatchUi.MenuItem(Rez.Strings.trackTitle, onOffLabel(propBool("track", true)), 3, null));
        menu.addItem(new WatchUi.MenuItem(Rez.Strings.dateTitle, onOffLabel(propBool("date", true)), 4, null));
        menu.addItem(new WatchUi.MenuItem(Rez.Strings.utcTitle, onOffLabel(propBool("utc", true)), 5, null));
        menu.addItem(new WatchUi.MenuItem(Rez.Strings.utcOffTitle, tzLabelStr(propNum("utcOffset", 0, -12, 14)), 6, null));
        menu.addItem(new WatchUi.MenuItem(Rez.Strings.batTitle, onOffLabel(propBool("bat", true)), 7, null));
        menu.addItem(new WatchUi.MenuItem(Rez.Strings.secTitle, onOffLabel(propBool("sec", true)), 8, null));
        menu.addItem(new WatchUi.MenuItem(Rez.Strings.desigTitle, textLabel("designation", "STEALTH"), 9, null));
        menu.addItem(new WatchUi.MenuItem(Rez.Strings.codeTitle, textLabel("refcode", "BU13"), 10, null));
        return menu;
    }

    static function themeLabel() as String {
        var t = propNum("theme", 0, 0, 3) as Number;
        if (t == 1) {
            return THEME_LABELS[1];
        }
        if (t == 2) {
            return THEME_LABELS[2];
        }
        if (t == 3) {
            return THEME_LABELS[3];
        }
        return THEME_LABELS[0];
    }

    static function onOffLabel(v as Lang.Boolean) as String {
        if (v) {
            return ONOFF_LABELS[0];
        }
        return ONOFF_LABELS[1];
    }

    static function textLabel(key as String, def as String) as String {
        var v = propStr(key, def);
        if (v.length() == 0) {
            return "Off";
        }
        return v;
    }

    // Submenu with the four themes.
    static function themeMenu() as WatchUi.Menu2 {
        var menu = new WatchUi.Menu2({:title => Rez.Strings.themeTitle});
        for (var i = 0; i < THEME_LABELS.size(); i++) {
            menu.addItem(new WatchUi.MenuItem(THEME_LABELS[i], null, i, null));
        }
        return menu;
    }

    // Submenu with the two on/off choices for a boolean property.
    static function onOffMenu(title) as WatchUi.Menu2 {
        var menu = new WatchUi.Menu2({:title => title});
        menu.addItem(new WatchUi.MenuItem(ONOFF_LABELS[0], null, 1, null));
        menu.addItem(new WatchUi.MenuItem(ONOFF_LABELS[1], null, 0, null));
        return menu;
    }

    // Submenu with UTC offsets -12..+14.
    static function utcMenu() as WatchUi.Menu2 {
        var menu = new WatchUi.Menu2({:title => Rez.Strings.utcOffTitle});
        for (var o = -12; o <= 14; o++) {
            menu.addItem(new WatchUi.MenuItem(tzLabelStr(o), null, o, null));
        }
        return menu;
    }

    // Submenu with the preset texts (fallback where TextPicker is missing).
    // Item ids carry the preset string itself, so the shared delegate can
    // store it verbatim.
    static function presetMenu(key as String, title) as WatchUi.Menu2 {
        var menu = new WatchUi.Menu2({:title => title});
        for (var i = 0; i < TEXT_PRESETS.size(); i++) {
            var lab = TEXT_PRESETS[i];
            if (lab.length() == 0) {
                lab = "Off";
            }
            menu.addItem(new WatchUi.MenuItem(lab, null, TEXT_PRESETS[i], null));
        }
        return menu;
    }

    // Push a submenu (or text picker) for a top-level selection.
    static function openSubmenu(id) as Void {
        if (id == 1) {
            WatchUi.pushView(themeMenu(), new SettingsMenuDelegate("theme"), WatchUi.SLIDE_LEFT);
        } else if (id == 2) {
            WatchUi.pushView(onOffMenu(Rez.Strings.ringTitle), new SettingsMenuDelegate("ring24"), WatchUi.SLIDE_LEFT);
        } else if (id == 3) {
            WatchUi.pushView(onOffMenu(Rez.Strings.trackTitle), new SettingsMenuDelegate("track"), WatchUi.SLIDE_LEFT);
        } else if (id == 4) {
            WatchUi.pushView(onOffMenu(Rez.Strings.dateTitle), new SettingsMenuDelegate("date"), WatchUi.SLIDE_LEFT);
        } else if (id == 5) {
            WatchUi.pushView(onOffMenu(Rez.Strings.utcTitle), new SettingsMenuDelegate("utc"), WatchUi.SLIDE_LEFT);
        } else if (id == 6) {
            WatchUi.pushView(utcMenu(), new SettingsMenuDelegate("utcOffset"), WatchUi.SLIDE_LEFT);
        } else if (id == 7) {
            WatchUi.pushView(onOffMenu(Rez.Strings.batTitle), new SettingsMenuDelegate("bat"), WatchUi.SLIDE_LEFT);
        } else if (id == 8) {
            WatchUi.pushView(onOffMenu(Rez.Strings.secTitle), new SettingsMenuDelegate("sec"), WatchUi.SLIDE_LEFT);
        } else if (id == 9) {
            openTextEntry("designation", Rez.Strings.desigTitle);
        } else if (id == 10) {
            openTextEntry("refcode", Rez.Strings.codeTitle);
        }
    }

    // Free text entry via the system TextPicker when available, otherwise a
    // preset list.
    static function openTextEntry(key as String, title) as Void {
        if (WatchUi has :TextPicker) {
            WatchUi.pushView(new WatchUi.TextPicker(propStr(key, "")),
                             new SettingsTextDelegate(key), WatchUi.SLIDE_LEFT);
        } else {
            WatchUi.pushView(presetMenu(key, title), new SettingsMenuDelegate(key), WatchUi.SLIDE_LEFT);
        }
    }

    // Apply a submenu choice and return to the top menu showing fresh values.
    static function choose(key as String, value) as Void {
        try {
            Application.Properties.setValue(key, value);
        } catch (ex instanceof Lang.Exception) {
            // storage failure: keep the old value, nothing else to do
        }
        WatchUi.switchToView(topMenu(), new SettingsTopDelegate(), WatchUi.SLIDE_RIGHT);
        WatchUi.requestUpdate();
    }

}

// Delegate for the top-level menu.
class SettingsTopDelegate extends WatchUi.Menu2InputDelegate {

    function initialize() {
        Menu2InputDelegate.initialize();
    }

    function onSelect(menuItem as WatchUi.MenuItem) as Void {
        SettingsMenu.openSubmenu(menuItem.getId());
    }

}

// Delegate for value submenus whose item ids are the stored values
// (theme index, UTC offset, 0/1 toggles).
class SettingsMenuDelegate extends WatchUi.Menu2InputDelegate {

    private var _key;

    function initialize(key) {
        Menu2InputDelegate.initialize();
        _key = key;
    }

    function onSelect(menuItem as WatchUi.MenuItem) as Void {
        SettingsMenu.choose(_key, menuItem.getId());
    }

}

// Delegate for text entry: stores every keystroke state, returns to the menu
// when the picker is dismissed.
class SettingsTextDelegate extends WatchUi.TextPickerDelegate {

    private var _key;

    function initialize(key) {
        WatchUi.TextPickerDelegate.initialize();
        _key = key;
    }

    function onTextEntered(text as String, changed as Lang.Boolean) as Lang.Boolean {
        try {
            Application.Properties.setValue(_key, text);
        } catch (ex instanceof Lang.Exception) {
        }
        WatchUi.requestUpdate();
        return true;
    }

    function onCancel() as Lang.Boolean {
        WatchUi.switchToView(SettingsMenu.topMenu(), new SettingsTopDelegate(), WatchUi.SLIDE_RIGHT);
        return true;
    }

}
