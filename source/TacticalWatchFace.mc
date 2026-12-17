// Analogue Tactical — a tactical analogue watch face for the fenix 8 family.
//
// Design (see tools/render_mockup.py for a pixel-accurate preview):
//   - black dial, cream lume Arabic numerals 1-12, lume dots at the odd
//     hours, lume bars at 3/6/9 and a lume triangle at 12
//   - outer minute track with 05..60 numerals (30 replaced by the GARMIN
//     wordmark), tan/khaki inner 24-hour ring with a sunrise marker
//   - date window at 3 o'clock (weekday + day), UTC sub-dial at 6 o'clock
//     with battery level, sword-shaped lume hands, steel second hand with
//     a red tip
//   - small designation / model-code text at the bottom
//
// Everything is configurable on the watch: tap the face to open the
// settings menu (tap-to-settings like the reference faces in garmin-core).
// Settings are stored as application properties so the Connect IQ phone
// app can edit them too.

import Toybox.Application;
import Toybox.WatchUi;
import Toybox.Graphics;
import Toybox.System;
import Toybox.Math;
import Toybox.Time;
import Toybox.Lang;
import Toybox.Timer;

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

    // ---- theme palettes (primary lume, tan accent, grey, steel, red, bg)
    var _pri;
    var _acc;
    var _gry;
    var _stl;
    var _red;
    var _bg;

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

    private var _timer;
    private var _lastMinute = -1;

    function initialize() {
        WatchFace.initialize();
        _timer = new Timer.Timer();
    }

    function onShow() as Void {
        _timer.start(method(:onTimer), 1000, true);
        WatchUi.requestUpdate();
    }

    function onHide() as Void {
        _timer.stop();
    }

    // System drops to low power after ~10 s without a gesture: stop the
    // per-second repaint so the second hand does not burn the battery.
    function onEnterSleep() as Void {
        _timer.stop();
    }

    // Gesture / wake: back to full brightness and resume ticking.
    function onExitSleep() as Void {
        _timer.start(method(:onTimer), 1000, true);
        WatchUi.requestUpdate();
    }

    // 1 Hz tick: repaint every second while the second hand is shown,
    // otherwise only when the minute changes.
    function onTimer() as Void {
        if (_secOn) {
            WatchUi.requestUpdate();
            return;
        }
        var ct = System.getClockTime();
        if (ct.min != _lastMinute) {
            _lastMinute = ct.min;
            WatchUi.requestUpdate();
        }
    }

    // ------------------------------------------------------------- settings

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
            _pri = 0xE2453A;
            _acc = 0xA33327;
            _gry = 0x8A4A42;
            _stl = 0xB08781;
            _red = 0xE2453A;
            _bg = 0x0A0605;
        } else if (_theme == 2) {
            // stealth green
            _pri = 0x4CD06A;
            _acc = 0x2E8B47;
            _gry = 0x47775A;
            _stl = 0x8FB89A;
            _red = 0x4CD06A;
            _bg = 0x050A06;
        } else if (_theme == 3) {
            // arctic
            _pri = 0xF2F5F7;
            _acc = 0xA9B6BD;
            _gry = 0x8D979C;
            _stl = 0xB9C0C4;
            _red = 0xC0392B;
            _bg = 0x07090B;
        } else {
            // tactical lume (default, matches the reference art)
            _pri = 0xE8E4D0;
            _acc = 0xC79F6E;
            _gry = 0x808478;
            _stl = 0x9BA1A6;
            _red = 0xC0392B;
            _bg = 0x060806;
        }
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

        if (_track) {
            drawMinuteTrack(dc, cx, cy, R, s);
        }
        drawHourMarkers(dc, cx, cy, R, s);
        drawHourNumerals(dc, cx, cy, R, s);
        if (_ring24) {
            draw24Ring(dc, cx, cy, R, s);
        }
        if (_dateWin) {
            drawDateWindow(dc, cx, cy, R, s);
        }
        if (_utcOn) {
            drawSubdial(dc, cx, cy, R, s);
        }
        drawFooter(dc, cx, cy, R, s);
        drawHands(dc, cx, cy, R, s);

        _lastMinute = System.getClockTime().min;
    }

    // Polar -> cartesian. deg 0 = 12 o'clock, clockwise positive.
    function pol(cx, cy, r, deg) {
        var a = deg * Math.PI / 180.0;
        return [cx + r * Math.sin(a), cy - r * Math.cos(a)];
    }

    // Outer minute track: minor ticks every minute, major ticks + tan
    // numerals every five minutes ("30" is skipped, the wordmark sits there).
    function drawMinuteTrack(dc as Dc, cx, cy, R, s) as Void {
        var majorW = s * 0.008;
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
            dc.setColor(major ? _pri : _gry, _bg);
            dc.setPenWidth(major ? majorW : minorW);
            dc.drawLine(p0[0], p0[1], p1[0], p1[1]);
        }
        dc.setPenWidth(1);
        dc.setColor(_acc, _bg);
        for (var m2 = 5; m2 <= 60; m2 += 5) {
            if (m2 == 30) {
                // wordmark takes this slot
                continue;
            }
            var p = pol(cx, cy, R * 0.905, m2 * 6);
            dc.drawText(p[0], p[1], Graphics.FONT_SYSTEM_TINY,
                        minuteLabel(m2), Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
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

    // Lume triangle at 12, lume dots at 1/2/4/5/7/8/10/11, lume bars at 3/6/9.
    function drawHourMarkers(dc as Dc, cx, cy, R, s) as Void {
        dc.setColor(_pri, _bg);
        // triangle at 12
        var tw = s * 0.030;
        var tipY = cy - R * 0.760;
        var baseY = cy - R * 0.690;
        dc.fillPolygon([[cx - tw, baseY], [cx + tw, baseY], [cx, tipY]]);
        // dots
        var dotR = s * 0.020;
        if (dotR < 2) {
            dotR = 2;
        }
        // dots at the odd hours plus the two flanking the 12 triangle
        var dots = [1, 2, 4, 5, 7, 8, 10, 11, -9, 9];
        for (var i = 0; i < dots.size(); i++) {
            var p = pol(cx, cy, R * 0.720, dots[i] * 30);
            dc.fillCircle(p[0], p[1], dotR);
        }
        // bars at 3 / 6 / 9
        dc.setPenWidth(s * 0.026);
        for (var k = 0; k < 3; k++) {
            var deg = (k + 3) * 90;
            var pa = pol(cx, cy, R * 0.692, deg);
            var pb = pol(cx, cy, R * 0.748, deg);
            dc.drawLine(pa[0], pa[1], pb[0], pb[1]);
        }
        dc.setPenWidth(1);
    }

    // Big cream Arabic hour numerals.
    function drawHourNumerals(dc as Dc, cx, cy, R, s) as Void {
        dc.setColor(_pri, _bg);
        var font = Graphics.FONT_SYSTEM_NUMBER_HOT;
        for (var h = 1; h <= 12; h++) {
            var p = pol(cx, cy, R * 0.585, h * 30);
            dc.drawText(p[0], p[1], font, h.toString(),
                        Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        }
    }

    // Tan inner 24-hour ring; the 15 slot is skipped when the date window
    // occupies 3 o'clock.
    function draw24Ring(dc as Dc, cx, cy, R, s) as Void {
        dc.setColor(_acc, _bg);
        var font = Graphics.FONT_SYSTEM_TINY;
        for (var h = 0; h < 12; h++) {
            if (h == 3 && _dateWin) {
                continue;
            }
            var v = (h == 0) ? 24 : h + 12;
            var p = pol(cx, cy, R * 0.440, h * 30);
            dc.drawText(p[0], p[1], font, v.toString(),
                        Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        }
        drawSunrise(dc, cx, cy, R, s);
    }

    // Small sunrise marker below the 24: horizon line, half sun, three rays.
    function drawSunrise(dc as Dc, cx, cy, R, s) as Void {
        var y = cy - R * 0.320;
        var r = s * 0.016;
        dc.setColor(_acc, _bg);
        // half sun (disc masked by the background below the horizon)
        dc.fillCircle(cx, y, r);
        dc.setColor(_bg, _bg);
        dc.fillRectangle(cx - r - 2, y, 2 * r + 4, r + 3);
        // horizon
        dc.setColor(_acc, _bg);
        dc.setPenWidth(s * 0.005);
        dc.drawLine(cx - r * 2.2, y, cx + r * 2.2, y);
        // rays
        dc.drawLine(cx, y - r - s * 0.014, cx, y - r - 1);
        dc.drawLine(cx - r * 1.5, y - r * 0.9, cx - r * 0.9, y - r * 0.5);
        dc.drawLine(cx + r * 1.5, y - r * 0.9, cx + r * 0.9, y - r * 0.5);
        dc.setPenWidth(1);
    }

    // Date window at 3 o'clock: weekday abbreviation + day of month.
    function drawDateWindow(dc as Dc, cx, cy, R, s) as Void {
        var wW = R * 0.26;
        var wH = R * 0.12;
        var wcx = cx + R * 0.42;
        var x0 = wcx - wW / 2;
        var y0 = cy - wH / 2;
        dc.setColor(_bg, _bg);
        dc.fillRectangle(x0, y0, wW, wH);
        dc.setColor(_pri, _bg);
        dc.setPenWidth(s * 0.004);
        dc.drawRectangle(x0, y0, wW, wH);
        dc.setPenWidth(1);
        dc.drawText(wcx, cy, Graphics.FONT_SYSTEM_SMALL, dayAbbr() + " " + dayOfMonth(),
                    Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
    }

    // UTC sub-dial at 6 o'clock: ring, UTC label, HH:MM and battery row.
    function drawSubdial(dc as Dc, cx, cy, R, s) as Void {
        var scx = cx;
        var scy = cy + R * 0.32;
        var sr = R * 0.20;
        dc.setColor(_gry, _bg);
        dc.setPenWidth(s * 0.004);
        dc.drawCircle(scx, scy, sr);
        dc.setPenWidth(1);
        dc.setColor(_pri, _bg);
        dc.drawText(scx, scy - sr * 0.55, Graphics.FONT_SYSTEM_TINY, "UTC",
                    Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        dc.drawText(scx, scy, Graphics.FONT_SYSTEM_SMALL, utcString(),
                    Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        if (_batOn) {
            var by = scy + sr * 0.55;
            var bw = s * 0.045;
            var bh = s * 0.024;
            var bx = scx - s * 0.075;
            dc.setColor(_pri, _bg);
            dc.setPenWidth(s * 0.004);
            dc.drawRectangle(bx, by - bh / 2, bw, bh);
            dc.fillRectangle(bx + bw, by - bh / 4, s * 0.007, bh / 2);
            var lvl = batteryLevel();
            var fw = (bw - 4) * lvl / 100.0;
            if (fw > 0) {
                dc.fillRectangle(bx + 2, by - bh / 2 + 2, fw, bh - 4);
            }
            dc.setPenWidth(1);
            dc.drawText(bx + bw + s * 0.055, by, Graphics.FONT_SYSTEM_TINY,
                        batteryLabel(), Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        }
    }

    // Lower dial text: model code left, designation right, GARMIN wordmark
    // centred where the "30" minute numeral would be.
    function drawFooter(dc as Dc, cx, cy, R, s) as Void {
        dc.setColor(_gry, _bg);
        if (_code.length() > 0) {
            dc.drawText(cx - R * 0.30, cy + R * 0.70, Graphics.FONT_SYSTEM_TINY, _code,
                        Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        }
        if (_desig.length() > 0) {
            dc.drawText(cx + R * 0.30, cy + R * 0.70, Graphics.FONT_SYSTEM_TINY, _desig,
                        Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        }
        // wordmark bitmap is 108x16; centre it where the "30" numeral goes
        var wm = WatchUi.loadResource(Rez.Drawables.GarminWordmark) as WatchUi.BitmapResource;
        dc.drawBitmap(cx - 54, cy + R * 0.90 - 8, wm);
    }

    // Sword-shaped lume hands with a dark outline + steel/red second hand.
    function drawHands(dc as Dc, cx, cy, R, s) as Void {
        var ct = System.getClockTime();
        var hourAng = ((ct.hour % 12) + ct.min / 60.0) * 30.0;
        var minAng = (ct.min + ct.sec / 60.0) * 6.0;
        var secAng = ct.sec * 6.0;

        drawHand(dc, cx, cy, hourAng, R * 0.42, R * 0.10, s * 0.036, _pri);
        drawHand(dc, cx, cy, minAng, R * 0.66, R * 0.10, s * 0.032, _pri);

        if (_secOn) {
            var tail = pol(cx, cy, -R * 0.14, secAng);
            var tip = pol(cx, cy, R * 0.74, secAng);
            var red0 = pol(cx, cy, R * 0.52, secAng);
            dc.setColor(_stl, _bg);
            dc.setPenWidth(s * 0.006);
            dc.drawLine(tail[0], tail[1], tip[0], tip[1]);
            dc.setColor(_red, _bg);
            dc.drawLine(red0[0], red0[1], tip[0], tip[1]);
            dc.setPenWidth(1);
        }

        // centre cap
        dc.setColor(0x000000, _bg);
        dc.fillCircle(cx, cy, s * 0.030);
        dc.setColor(_stl, _bg);
        dc.setPenWidth(s * 0.004);
        dc.drawCircle(cx, cy, s * 0.030);
        dc.setPenWidth(1);
        dc.setColor(_pri, _bg);
        dc.fillCircle(cx, cy, s * 0.008);
    }

    // Filled sword-shaped hand: dark outline polygon behind a lume polygon.
    function drawHand(dc as Dc, cx, cy, ang, len, tail, wid, fillCol) as Void {
        var a = ang * Math.PI / 180.0;
        var cs = Math.cos(a);
        var sn = Math.sin(a);
        var e = 2.0;
        var ip = [[-wid / 2, tail], [-wid * 0.32, -len * 0.60], [0, -len],
                  [wid * 0.32, -len * 0.60], [wid / 2, tail]];
        var op = [[-(wid / 2 + e), tail + e], [-(wid * 0.32 + e), -len * 0.60],
                  [0, -(len + e)], [wid * 0.32 + e, -len * 0.60], [wid / 2 + e, tail + e]];
        dc.setColor(0x000000, _bg);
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
                if (b != null && b >= 0 && b <= 100) {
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
