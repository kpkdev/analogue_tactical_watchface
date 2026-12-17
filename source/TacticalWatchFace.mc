// Analogue Tactical — a mil-spec field watch face for the fenix 8 family.
//
// Design ("A-11" field-instrument DNA):
//   - flat matte charcoal dial, warm pale-sand lume, muted taupe sub-text,
//     single red accent on the seconds-hand counterweight
//   - gunmetal chapter ring with fine minute hashes + 5-minute numerals
//   - lume triangle + dots + batons, Barlow Condensed 12-hour numerals
//   - tan/taupe inner 24-hour military ring with sunrise marker
//   - chunky syringe hands with matte-black borders, needle seconds hand
//   - sun-event readout under the 24, date window at 3, UTC + battery
//     sub-dial at 6, flavour text at the bottom edge
//   - low-power (AOD) mode: seconds hand hidden, lume dimmed, only hands,
//     primary indices and key telemetry stay visible
//
// Text is drawn from baked Barlow Condensed bitmap fonts (resources/fonts,
// SIL OFL). Everything is configurable on the watch: tap the face to open
// the settings menu (same settings are editable from the phone app).

import Toybox.Application;
import Toybox.WatchUi;
import Toybox.Graphics;
import Toybox.System;
import Toybox.Math;
import Toybox.Time;
import Toybox.Lang;
import Toybox.Timer;
import Toybox.Complications;

class AnalogueTacticalApp extends Application.AppBase {

    function initialize() {
        AppBase.initialize();
    }

    function getInitialView() as [Views] or [Views, InputDelegates] {
        // Tap on the face opens the on-watch settings menu.
        return [new TacticalWatchFace(), new FaceTapDelegate()];
    }

    // On-watch settings UI (Menu2-based); also reachable from the system
    // watch-face settings entry via openAppSettingsEditor().
    function getSettingsView() as [Views] or [Views, InputDelegates] or Null {
        return [SettingsMenu.topMenu(), new SettingsTopDelegate()];
    }

}

// Tap anywhere on the face opens the on-watch settings menu.
class FaceTapDelegate extends WatchUi.WatchFaceDelegate {

    function initialize() {
        WatchFaceDelegate.initialize();
    }

    function onTap(clickEvent as ClickEvent) as Lang.Boolean {
        WatchUi.pushView(SettingsMenu.topMenu(), new SettingsTopDelegate(), WatchUi.SLIDE_UP);
        return true;
    }

}

class TacticalWatchFace extends WatchUi.WatchFace {

    // ---- theme palettes: lume, muted off-white, taupe, dim, ring, steel,
    //      red accent, hand border, background (matte charcoal)
    var _pri;
    var _mut;
    var _sec;
    var _dim;
    var _ring;
    var _stl;
    var _red;
    var _bg;
    var _edge;
    // dimmed variants used in low-power mode
    var _ePri;
    var _eMut;
    var _eSec;
    var _eDim;
    var _eRing;
    var _eStl;
    var _eRed;

    // ---- cached settings (refreshed every update)
    var _theme = 0;
    var _ring24 = true;
    var _track = true;
    var _dateWin = true;
    var _utcOn = true;
    var _uoff = 0;
    var _batOn = true;
    var _secOn = true;
    var _desig = "STEALTH";
    var _code = "BU13";

    // ---- bitmap fonts (Barlow Condensed bitmaps), with system fallbacks
    private var _fHours;
    private var _fRing;
    private var _fTele;
    private var _fBezel;

    private var _timer;
    private var _lastMinute = -1;
    private var _sleep = false;
    private var _sunId;
    private var _setId;

    function initialize() {
        WatchFace.initialize();
        _timer = new Timer.Timer();
    }

    function onLayout(dc as Dc) as Void {
        loadFonts();
        _sunId = new Complications.Id(Complications.COMPLICATION_TYPE_SUNRISE);
        _setId = new Complications.Id(Complications.COMPLICATION_TYPE_SUNSET);
        Complications.subscribeToUpdates(_sunId);
        Complications.subscribeToUpdates(_setId);
        Complications.registerComplicationChangeCallback(method(:onCompChange));
    }

    function onShow() as Void {
        _timer.start(method(:onTimer), 1000, true);
        WatchUi.requestUpdate();
    }

    function onHide() as Void {
        _timer.stop();
    }

    // Low-power / always-on mode: stop ticking and repaint once in the dimmed,
    // minimal state (no second hand, no minute track, no 24h ring).
    function onEnterSleep() as Void {
        _sleep = true;
        _timer.stop();
        WatchUi.requestUpdate();
    }

    // Gesture / wake: back to the full face.
    function onExitSleep() as Void {
        _sleep = false;
        _timer.start(method(:onTimer), 1000, true);
        WatchUi.requestUpdate();
    }

    // Sun times changed underneath us: repaint (throttled to the minute).
    function onCompChange(id as Complications.Id) as Void {
        var ct = System.getClockTime();
        if (ct.min != _lastMinute) {
            _lastMinute = ct.min;
            WatchUi.requestUpdate();
        }
    }

    // 1 Hz tick: repaint every second while the second hand is shown,
    // otherwise only when the minute changes.
    function onTimer() as Void {
        if (_secOn and !_sleep) {
            WatchUi.requestUpdate();
            return;
        }
        var ct = System.getClockTime();
        if (ct.min != _lastMinute) {
            _lastMinute = ct.min;
            WatchUi.requestUpdate();
        }
    }

    // ------------------------------------------------------------ settings

    function readSettings() as Void {
        _theme = propNum("theme", 0, 0, 3) as Number;
        _ring24 = propBool("ring24", true);
        _track = propBool("track", true);
        _dateWin = propBool("date", true);
        _utcOn = propBool("utc", true);
        _uoff = propNum("utcOffset", 0, -12, 14) as Number;
        _batOn = propBool("bat", true);
        _secOn = propBool("sec", true);
        _desig = propStr("designation", "STEALTH");
        _code = propStr("refcode", "BU13");
        applyTheme();
    }

    function applyTheme() as Void {
        if (_theme == 1) {
            // stealth red
            _pri = 0xD8483A;
            _mut = 0xA8574C;
            _sec = 0x8A4A42;
            _dim = 0x573832;
            _ring = 0x1D1514;
            _stl = 0x8A6A64;
            _red = 0xD8483A;
            _bg = 0x120D0C;
            _edge = 0x0D0807;
        } else if (_theme == 2) {
            // stealth green
            _pri = 0x53C96E;
            _mut = 0x6FA07C;
            _sec = 0x4A7A55;
            _dim = 0x33523C;
            _ring = 0x141A15;
            _stl = 0x6E8A76;
            _red = 0x53C96E;
            _bg = 0x0B100C;
            _edge = 0x070D08;
        } else if (_theme == 3) {
            // arctic
            _pri = 0xF2F5F7;
            _mut = 0xC2CAD0;
            _sec = 0x8D979C;
            _dim = 0x5A6469;
            _ring = 0x181C20;
            _stl = 0x9AA4AA;
            _red = 0xB83B2E;
            _bg = 0x0E1114;
            _edge = 0x0A0D10;
        } else {
            // tactical lume (default): matte charcoal + warm pale sand
            _pri = 0xE4DFC8;
            _mut = 0xB9B3A1;
            _sec = 0x8A8475;
            _dim = 0x55524A;
            _ring = 0x1A1A18;
            _stl = 0x84898C;
            _red = 0xB83B2E;
            _bg = 0x10100F;
            _edge = 0x0D0D0C;
        }
        // dimmed variants for low-power mode: pull 45% of the way to the bg
        _ePri = blend(_pri);
        _eMut = blend(_mut);
        _eSec = blend(_sec);
        _eDim = blend(_dim);
        _eRing = blend(_ring);
        _eStl = blend(_stl);
        _eRed = blend(_red);
    }

    function blend(c as Number) as Number {
        var r = (c >> 16) & 0xFF;
        var g = (c >> 8) & 0xFF;
        var b = c & 0xFF;
        var br = (_bg >> 16) & 0xFF;
        var bg2 = (_bg >> 8) & 0xFF;
        var bb = _bg & 0xFF;
        r = (r * 55 + br * 45) / 100;
        g = (g * 55 + bg2 * 45) / 100;
        b = (b * 55 + bb * 45) / 100;
        return (r << 16) | (g << 8) | b;
    }

    function col(c as Number) as Number {
        if (_sleep) {
            if (c == _pri) { return _ePri; }
            if (c == _mut) { return _eMut; }
            if (c == _sec) { return _eSec; }
            if (c == _dim) { return _eDim; }
            if (c == _ring) { return _eRing; }
            if (c == _stl) { return _eStl; }
            if (c == _red) { return _eRed; }
        }
        return c;
    }

    // ------------------------------------------------------------ fonts

    function loadFonts() as Void {
        try {
            _fHours = WatchUi.loadResource(Rez.Fonts.hoursLg);
            _fRing = WatchUi.loadResource(Rez.Fonts.ring24h);
            _fTele = WatchUi.loadResource(Rez.Fonts.telemetry);
            _fBezel = WatchUi.loadResource(Rez.Fonts.bezelMin);
        } catch (ex instanceof Lang.Exception) {
            // fall back to system fonts below
        }
    }

    function fHours() {
        if (_fHours == null) {
            return Graphics.FONT_SYSTEM_NUMBER_HOT;
        }
        return _fHours;
    }

    function fRing() {
        if (_fRing == null) {
            return Graphics.FONT_SYSTEM_TINY;
        }
        return _fRing;
    }

    function fTele() {
        if (_fTele == null) {
            return Graphics.FONT_SYSTEM_SMALL;
        }
        return _fTele;
    }

    function fBezel() {
        if (_fBezel == null) {
            return Graphics.FONT_SYSTEM_TINY;
        }
        return _fBezel;
    }

    // ---------------------------------------------------------------- draw

    function onUpdate(dc as Dc) as Void {
        readSettings();
        var w = dc.getWidth();
        var h = dc.getHeight();
        var s = w;               // square face: width drives the layout
        var cx = w / 2;
        var cy = h / 2;
        var R = s / 2;

        dc.setColor(_bg, _bg);
        dc.clear();

        if (!_sleep) {
            if (_track) {
                drawChapterRing(dc, cx, cy, R, s);
            }
        }
        drawHourMarkers(dc, cx, cy, R, s);
        drawHourNumerals(dc, cx, cy, R, s);
        if (_ring24 and !_sleep) {
            draw24Ring(dc, cx, cy, R, s);
            drawSunReadout(dc, cx, cy, R, s);
        }
        if (_dateWin) {
            drawDateWindow(dc, cx, cy, R, s);
        }
        if (_utcOn) {
            drawSubdial(dc, cx, cy, R, s);
        }
        if (!_sleep) {
            drawFooter(dc, cx, cy, R, s);
        }
        drawHands(dc, cx, cy, R, s);

        _lastMinute = System.getClockTime().min;
    }

    // Polar -> cartesian. deg 0 = 12 o'clock, clockwise positive.
    function pol(cx, cy, r, deg) {
        var a = deg * Math.PI / 180.0;
        return [cx + r * Math.sin(a), cy - r * Math.cos(a)];
    }

    // Gunmetal chapter ring band + minute hashes + 5-minute numerals.
    function drawChapterRing(dc as Dc, cx, cy, R, s) as Void {
        dc.setColor(col(_ring), _bg);
        dc.fillCircle(cx, cy, R * 0.965);
        dc.setColor(_bg, _bg);
        dc.fillCircle(cx, cy, R * 0.775);

        var majorW = s * 0.007;
        if (majorW < 2) {
            majorW = 2;
        }
        var minorW = s * 0.003;
        if (minorW < 1) {
            minorW = 1;
        }
        for (var m = 0; m < 60; m++) {
            var major = (m % 5) == 0;
            var r0 = R * (major ? 0.780 : 0.815);
            var r1 = R * 0.855;
            var p0 = pol(cx, cy, r0, m * 6);
            var p1 = pol(cx, cy, r1, m * 6);
            dc.setColor(col(major ? _mut : _dim), _bg);
            dc.setPenWidth(major ? majorW : minorW);
            dc.drawLine(p0[0], p0[1], p1[0], p1[1]);
        }
        dc.setPenWidth(1);
        dc.setColor(col(_mut), _bg);
        for (var m2 = 5; m2 <= 60; m2 += 5) {
            if (m2 == 30) {
                // wordmark takes this slot
                continue;
            }
            var p = pol(cx, cy, R * 0.905, m2 * 6);
            dc.drawText(p[0], p[1], fBezel(), minuteLabel(m2),
                        Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        }
    }

    function minuteLabel(m as Number) as String {
        if (m == 60) {
            return "60";
        }
        if (m < 10) {
            return "0" + m.toString();
        }
        return m.toString();
    }

    // Lume triangle at 12, lume dots at the odd hours + flanking 12,
    // thick baton bars at 3 / 6 / 9.
    function drawHourMarkers(dc as Dc, cx, cy, R, s) as Void {
        dc.setColor(col(_pri), _bg);
        var tw = s * 0.030;
        var tipY = cy - R * 0.760;
        var baseY = cy - R * 0.690;
        dc.fillPolygon([[cx - tw, baseY], [cx + tw, baseY], [cx, tipY]]);
        var dotR = s * 0.018;
        if (dotR < 2) {
            dotR = 2;
        }
        var dots = [1, 2, 4, 5, 7, 8, 10, 11, -9, 9];
        for (var i = 0; i < dots.size(); i++) {
            var p = pol(cx, cy, R * 0.720, dots[i] * 30);
            dc.fillCircle(p[0], p[1], dotR);
        }
        // thick rectangular batons at 3 / 6 / 9
        dc.setColor(col(_pri), _bg);
        dc.setPenWidth(s * 0.030);
        for (var k = 0; k < 3; k++) {
            var deg = (k + 3) * 90;
            var pa = pol(cx, cy, R * 0.690, deg);
            var pb = pol(cx, cy, R * 0.750, deg);
            dc.drawLine(pa[0], pa[1], pb[0], pb[1]);
        }
        dc.setPenWidth(1);
    }

    // Big Barlow Condensed 12-hour numerals in lume colour.
    function drawHourNumerals(dc as Dc, cx, cy, R, s) as Void {
        dc.setColor(col(_pri), _bg);
        var font = fHours();
        for (var h = 1; h <= 12; h++) {
            var p = pol(cx, cy, R * 0.585, h * 30);
            dc.drawText(p[0], p[1], font, h.toString(),
                        Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        }
    }

    // Inner 24-hour military ring in muted taupe. The 15 slot is skipped when
    // the date window occupies 3 o'clock, the 18 slot when the UTC sub-dial
    // occupies 6 o'clock (they would collide with the window / battery row).
    function draw24Ring(dc as Dc, cx, cy, R, s) as Void {
        dc.setColor(col(_sec), _bg);
        var font = fRing();
        for (var h = 0; h < 12; h++) {
            if (h == 3 && _dateWin) {
                continue;
            }
            if (h == 6 && _utcOn) {
                continue;
            }
            var v = (h == 0) ? 24 : h + 12;
            var p = pol(cx, cy, R * 0.440, h * 30);
            dc.drawText(p[0], p[1], font, v.toString(),
                        Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        }
    }

    // Sunrise marker + next sun event readout under the 24 marker.
    function drawSunReadout(dc as Dc, cx, cy, R, s) as Void {
        var iy = cy - R * 0.365;
        var r = s * 0.013;
        dc.setColor(col(_pri), _bg);
        dc.fillCircle(cx, iy, r);
        dc.setColor(_bg, _bg);
        dc.fillRectangle(cx - r - 1, iy, 2 * r + 2, r + 2);
        dc.setColor(col(_pri), _bg);
        dc.setPenWidth(s * 0.005);
        dc.drawLine(cx - r * 2.2, iy, cx + r * 2.2, iy);
        dc.drawLine(cx, iy - r - s * 0.012, cx, iy - r - 1);
        dc.setPenWidth(1);

        var txt = sunReadout();
        if (txt != null) {
            dc.setColor(col(_pri), _bg);
            dc.drawText(cx, cy - R * 0.290, fTele(), txt,
                        Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        }
    }

    // "SUNSET 16:53" / "SUNRISE 06:12" — whichever event comes next.
    function sunReadout() as String or Null {
        var sunS = sunSecs(_sunId);
        var setS = sunSecs(_setId);
        if (sunS == null and setS == null) {
            return null;
        }
        if (sunS == null) {
            return "SUNSET " + secsHm(setS);
        }
        var ct = System.getClockTime();
        var now = ct.hour * 3600 + ct.min * 60 + ct.sec;
        if (now < sunS) {
            return "SUNRISE " + secsHm(sunS);
        }
        if (setS != null and now < setS) {
            return "SUNSET " + secsHm(setS);
        }
        return "SUNRISE " + secsHm(sunS);
    }

    // Sun complication value -> seconds since midnight, or null.
    function sunSecs(id) as Number or Null {
        if (id == null) {
            return null;
        }
        try {
            var comp = Complications.getComplication(id);
            if (comp == null || comp.value == null) {
                return null;
            }
            var v = comp.value;
            if (v instanceof Lang.String) {
                var sv = v as String;
                if (sv.length() >= 5 and sv.substring(2, 3) == ":") {
                    var hh = parseNum(sv.substring(0, 2));
                    var mm = parseNum(sv.substring(3, 5));
                    if (hh != null and mm != null) {
                        return hh * 3600 + mm * 60;
                    }
                }
                return null;
            }
            if (v instanceof Lang.Number) {
                var n = v as Number;
                if (n >= 1000) {
                    return n % 86400;
                }
                return n * 60;
            }
        } catch (ex instanceof Lang.Exception) {
            return null;
        }
        return null;
    }

    function secsHm(secs as Number) as String {
        var hh = Math.floor(secs / 3600);
        var mm = Math.floor((secs - hh * 3600) / 60);
        return pad2(hh) + ":" + pad2(mm);
    }

    function parseNum(s as String) as Number or Null {
        var n = 0;
        var digits = 0;
        for (var i = 0; i < s.length(); i++) {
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
        return n;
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

    // Date window at 3 o'clock: thin dark-grey frame, all-caps weekday + day.
    function drawDateWindow(dc as Dc, cx, cy, R, s) as Void {
        var wW = R * 0.26;
        var wH = R * 0.12;
        var wcx = cx + R * 0.42;
        var x0 = wcx - wW / 2;
        var y0 = cy - wH / 2;
        dc.setColor(_bg, _bg);
        dc.fillRectangle(x0, y0, wW, wH);
        dc.setColor(col(_dim), _bg);
        dc.setPenWidth(s * 0.003);
        dc.drawRectangle(x0, y0, wW, wH);
        dc.setPenWidth(1);
        dc.setColor(col(_pri), _bg);
        dc.drawText(wcx, cy, fRing(), dayAbbr() + " " + dayOfMonth(),
                    Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
    }

    // UTC sub-dial at 6 o'clock: hairline ring, UTC label, HH:MM, battery.
    function drawSubdial(dc as Dc, cx, cy, R, s) as Void {
        var scx = cx;
        var scy = cy + R * 0.32;
        var sr = R * 0.20;
        dc.setColor(col(_dim), _bg);
        dc.setPenWidth(1);
        dc.drawCircle(scx, scy, sr);
        dc.setColor(col(_sec), _bg);
        dc.drawText(scx, scy - sr * 0.55, fTele(), "UTC",
                    Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        dc.setColor(col(_pri), _bg);
        dc.drawText(scx, scy, fTele(), utcString(),
                    Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        if (_batOn) {
            var by = scy + sr * 0.55;
            var bw = s * 0.040;
            var bh = s * 0.020;
            var bx = scx - s * 0.068;
            dc.setColor(col(_sec), _bg);
            dc.setPenWidth(1);
            dc.drawRectangle(bx, by - bh / 2, bw, bh);
            dc.fillRectangle(bx + bw, by - bh / 4, s * 0.006, bh / 2);
            var lvl = batteryLevel();
            var fw = (bw - 3) * lvl / 100.0;
            if (fw > 0) {
                dc.setColor(col(_pri), _bg);
                dc.fillRectangle(bx + 1, by - bh / 2 + 1, fw, bh - 2);
            }
            dc.setColor(col(_sec), _bg);
            dc.drawText(bx + bw + s * 0.050, by, fTele(), batteryLabel(),
                        Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        }
    }

    // Lower edge flavour text flanking the 6 o'clock baton + wordmark.
    function drawFooter(dc as Dc, cx, cy, R, s) as Void {
        dc.setColor(col(_sec), _bg);
        if (_code.length() > 0) {
            dc.drawText(cx - R * 0.30, cy + R * 0.70, fTele(), _code,
                        Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        }
        if (_desig.length() > 0) {
            dc.drawText(cx + R * 0.30, cy + R * 0.70, fTele(), _desig,
                        Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        }
        // wordmark bitmap is 108x16; centre it where the "30" numeral goes
        var wm = WatchUi.loadResource(Rez.Drawables.GarminWordmark) as WatchUi.BitmapResource;
        dc.drawBitmap(cx - 54, cy + R * 0.90 - 8, wm);
    }

    // Chunky syringe hands with matte-black borders + needle seconds hand.
    function drawHands(dc as Dc, cx, cy, R, s) as Void {
        var ct = System.getClockTime();
        var hourAng = ((ct.hour % 12) + ct.min / 60.0) * 30.0;
        var minAng = (ct.min + ct.sec / 60.0) * 6.0;
        var secAng = ct.sec * 6.0;

        drawHand(dc, cx, cy, hourAng, R * 0.42, R * 0.10, s * 0.050, col(_pri));
        drawHand(dc, cx, cy, minAng, R * 0.66, R * 0.10, s * 0.042, col(_pri));

        if (_secOn and !_sleep) {
            var tail = pol(cx, cy, -R * 0.12, secAng);
            var tailEnd = pol(cx, cy, -R * 0.20, secAng);
            var tip = pol(cx, cy, R * 0.74, secAng);
            dc.setColor(col(_stl), _bg);
            dc.setPenWidth(s * 0.006);
            dc.drawLine(tail[0], tail[1], tip[0], tip[1]);
            // red counterweight tail
            dc.setColor(col(_red), _bg);
            dc.setPenWidth(s * 0.010);
            dc.drawLine(tailEnd[0], tailEnd[1], tail[0], tail[1]);
            dc.setPenWidth(1);
        }

        // compact centre hub
        dc.setColor(col(_edge), _bg);
        dc.fillCircle(cx, cy, s * 0.022);
        dc.setColor(col(_stl), _bg);
        dc.setPenWidth(s * 0.004);
        dc.drawCircle(cx, cy, s * 0.022);
        dc.setPenWidth(1);
        dc.setColor(col(_pri), _bg);
        dc.fillCircle(cx, cy, s * 0.006);
    }

    // Filled syringe hand: matte-black outline polygon behind a lume polygon.
    function drawHand(dc as Dc, cx, cy, ang, len, tail, wid, fillCol) as Void {
        var a = ang * Math.PI / 180.0;
        var cs = Math.cos(a);
        var sn = Math.sin(a);
        var e = 2.0;
        var ip = [[-wid / 2, tail], [-wid * 0.34, -len * 0.62], [0, -len],
                  [wid * 0.34, -len * 0.62], [wid / 2, tail]];
        var op = [[-(wid / 2 + e), tail + e], [-(wid * 0.34 + e), -len * 0.62],
                  [0, -(len + e)], [wid * 0.34 + e, -len * 0.62], [wid / 2 + e, tail + e]];
        dc.setColor(col(_edge), _bg);
        dc.fillPolygon(rotPts(op, cx, cy, cs, sn));
        dc.setColor(fillCol, _bg);
        dc.fillPolygon(rotPts(ip, cx, cy, cs, sn));
    }

    function rotPts(pts, cx, cy, cs, sn) {
        var out = [];
        for (var i = 0; i < pts.size(); i++) {
            var x = pts[i][0];
            var y = pts[i][1];
            out.add([cx + x * cs - y * sn, cy + x * sn + y * cs]);
        }
        return out;
    }

    // ------------------------------------------------------------ helpers

    function batteryLevel() as Number {
        try {
            var st = System.getSystemStats();
            if (st != null) {
                var b = st.battery;
                if (b != null and b >= 0 and b <= 100) {
                    // battery is a Float; round + convert like the SDK samples
                    return (b + 0.5).toNumber();
                }
            }
        } catch (ex instanceof Lang.Exception) {
        }
        return 0;
    }

    function batteryLabel() as String {
        return batteryLevel().toString() + "%";
    }

    function utcString() as String {
        var t = Time.now().value() + _uoff * 3600;
        t = t % 86400;
        if (t < 0) {
            t = t + 86400;
        }
        var hh = Math.floor(t / 3600);
        var mm = Math.floor((t - hh * 3600) / 60);
        return pad2(hh) + ":" + pad2(mm);
    }

    function pad2(v as Number) as String {
        var s = Lang.format("$1$", [v]);
        if (v < 10) {
            s = "0" + s;
        }
        return s;
    }

    // Weekday abbreviation from the clock date (Zeller's congruence).
    function dayAbbr() as String {
        var info = Time.Gregorian.info(Time.now(), Time.FORMAT_SHORT);
        var y = info.year;
        var m = info.month;
        var d = info.day;
        if (m < 3) {
            m = m + 12;
            y = y - 1;
        }
        var K = y % 100;
        var J = Math.floor(y / 100);
        var h = (d + Math.floor((13 * (m + 1)) / 5) + K +
                 Math.floor(K / 4) + Math.floor(J / 4) + 5 * J) % 7;
        // h: 0 = Saturday .. 6 = Friday
        if (h == 0) { return "SAT"; }
        if (h == 1) { return "SUN"; }
        if (h == 2) { return "MON"; }
        if (h == 3) { return "TUE"; }
        if (h == 4) { return "WED"; }
        if (h == 5) { return "THU"; }
        return "FRI";
    }

    function dayOfMonth() as String {
        var info = Time.Gregorian.info(Time.now(), Time.FORMAT_SHORT);
        return info.day.toString();
    }

}
