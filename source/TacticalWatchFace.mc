// Analogue Tactical — artwork-driven watch face for the fenix 8 family.
//
// The static dial, compass markers, numerals, labels and icons come straight
// from the supplied 1024px artwork.  Only the live values (date, sub-dial
// complication and next sun event) are drawn with the Garmin
// Roboto Condensed system vector font.  The supplied hour,
// minute and second hand artwork is rotated around the dial centre.

import Toybox.Application;
import Toybox.Application.WatchFaceConfig;
import Toybox.WatchUi;
import Toybox.Graphics;
import Toybox.System;
import Toybox.Math;
import Toybox.Time;
import Toybox.Lang;
import Toybox.Complications;

const WEEKDAYS = ["", "SUN", "MON", "TUE", "WED", "THU", "FRI", "SAT"];
const FACE_INK = 0xCCD1B8;
const FACE_BG = 0x080A07;
// MIP artwork is converted to a warm monochrome ramp in tools/build_art.py.
// Keep these live-text colours on that same ramp.
const MIP_FACE_INK = 0xE2DCC7;
const MIP_FACE_BG = 0x0D0D0C;
// Dim ink for the AMOLED burn-in-protected always-on layout.
const SLEEP_INK = 0x6E7268;

// Measured clockwise-from-12 angles of the unmodified supplied hand artwork.
const HOUR_BASE_ANGLE = 350.0;
const MINUTE_BASE_ANGLE = 126.0;
const SECOND_BASE_ANGLE = 270.0;
// MIP Connect IQ cannot read the physical backlight state. High power lasts
// about 10 seconds after a gesture and can outlast the display timeout, so
// cap gesture-mode visibility at the typical 8-second backlight timeout.
const MIP_GESTURE_MS = 8000;

// Text centres measured from the reference ink, in the 1024 design space.
const DATE_X = 750.71;
const DATE_Y = 514.23;
// The old sub-dial ring is gone.  The lowest complication is drawn in the
// same style as the sunrise readout at the top, as two centred rows (name
// above value) around the old sub-dial's centre.
const SUBDIAL_X = 512.0;
const SUBDIAL_LABEL_Y = 681.99;
const SUBDIAL_VALUE_Y = 741.11;
const SUN_X = 518.69;
const SUN_Y = 374.24;

// Native watch-face editor complication slot ids (see resources/configs/watchface.xml).
const SLOT_DATE = 1;
const SLOT_SUBDIAL = 2;
const SLOT_SUN = 3;

// fitText cache slots (label and value of the sub-dial fit separately).
const FIT_DATE = 0;
const FIT_SUB_LABEL = 1;
const FIT_SUB_VALUE = 2;
const FIT_SUN = 3;

// Tap/highlight bounds of the three configurable fields, in design pixels.
const SLOT_DATE_RECT = [641, 470, 223, 89];
const SLOT_SUBDIAL_RECT = [376, 597, 272, 236];
const SLOT_SUN_RECT = [367, 276, 303, 128];

class AnalogueTacticalApp extends Application.AppBase {

    private var _editMode = false;
    private var _view = null;

    function initialize() {
        AppBase.initialize();
        _view = new TacticalWatchFace();
    }

    function onStart(state as Dictionary?) as Void {
        _editMode = false;
        if (state != null) {
            var launched = state[:launchedFromWatchFaceSettingsEditor];
            if (launched instanceof Lang.Boolean) {
                _editMode = launched as Lang.Boolean;
            }
        }
        if (_view != null) {
            _view.onSettingsChanged();
        }
    }

    // Phone-side settings changed: forward to the face (reads the property
    // once and marks its cache dirty).
    function onSettingsChanged() as Void {
        if (_view != null) {
            _view.onSettingsChanged();
        }
    }

    function getInitialView() as [Views] or [Views, InputDelegates] {
        if (_view == null) {
            _view = new TacticalWatchFace();
        }
        return [_view, new FaceTapDelegate(_view, _editMode)];
    }

    function getSettingsView() as [Views] or [Views, InputDelegates] or Null {
        return [SettingsMenu.topMenu(), new SettingsTopDelegate()];
    }

}

function getApp() as AnalogueTacticalApp {
    return Application.getApp() as AnalogueTacticalApp;
}

// Tap anywhere on the face opens the small on-watch settings menu.
class FaceTapDelegate extends WatchUi.WatchFaceDelegate {

    private var _view;
    private var _editMode = false;

    function initialize(view, editMode) {
        WatchFaceDelegate.initialize();
        _view = view;
        _editMode = editMode;
    }

    function onPowerBudgetExceeded(powerInfo as WatchUi.WatchFacePowerInfo) as Void {
        if (_view != null) {
            _view.markPartialUpdatesExceeded();
        }
    }

    function onTap(clickEvent as ClickEvent) as Lang.Boolean {
        if (_editMode) {
            var tap = clickEvent.getCoordinates();
            var slot = _view.getSlotAt(tap[0], tap[1]);
            if (slot != null) {
                setSelectedComplication(slot);
                return true;
            }
            return false;
        }
        WatchUi.pushView(SettingsMenu.topMenu(), new SettingsTopDelegate(), WatchUi.SLIDE_UP);
        return true;
    }

    function getComplicationDrawable(complication as WatchFaceConfig.ComplicationRef) as WatchUi.Drawable or WatchUi.ComplicationDrawableRef or Null {
        if (!_editMode or _view == null) {
            return null;
        }
        return _view.makeSlotDrawable(complication.uniqueIdentifier);
    }

    function onWatchFaceConfigEdited(options as {:configId as WatchFaceConfig.Id, :type as WatchUi.WatchFaceConfigType?, :committed as Lang.Boolean}) as Void {
        if (_view == null) {
            return;
        }
        var settings = null;
        try {
            var id = options[:configId];
            if (id != null) {
                settings = WatchFaceConfig.getSettings(id);
            }
            if (settings == null) {
                settings = WatchFaceConfig.getSettings(null);
            }
        } catch (ex instanceof Lang.Exception) {
        }
        if (settings != null) {
            _view.applyWatchFaceConfig(settings);
        }
    }

}

// A minimal drawable used only for the native editor's complication highlight.
class SlotHighlight extends WatchUi.Drawable {

    function initialize(options as Dictionary) {
        Drawable.initialize(options);
    }

    function draw(dc as Dc) as Void {
    }

}

class TacticalWatchFace extends WatchUi.WatchFace {

    private var _lastMinute = -1;
    private var _sleep = false;
    private var _secMode = SEC_MODE_ON;
    private var _ringMode = RING_DIM;
    private var _partialUpdatesAllowed = true;
    private var _lastSecond = -1;
    private var _gestureUntil = 0;
    private var _lastCompUpdate = 0;
    private var _compPending = false;
    private var _subscribedIds as Array<Complications.Id> = [];

    private var _w = 454;
    private var _h = 454;
    private var _k = 0.443359375;
    private var _cx = 227;
    private var _cy = 227;

    private var _bg;
    private var _hourHand;
    private var _minuteHand;
    private var _secondHand;
    private var _fDate;
    private var _fSun;

    // Selected complication ids for the date window, sub-dial and sun row.
    // The native editor supplies the defaults for each slot.
    private var _slotDateId = null;
    private var _slotSubId = null;
    private var _slotSunId = null;
    private var _batteryId = null;
    private var _sunriseId = null;
    private var _sunsetId = null;

    // Full-screen cache of the static face layer (artwork + live text).
    private var _cache as Graphics.BufferedBitmapReference or Null;
    private var _cacheDirty = true;

    // Last fitted text per logical slot; fitText() only re-measures when the
    // input value actually changes.
    private var _fitInput as Array<String or Null> = [null, null, null, null];
    private var _fitOutput as Array<String or Null> = [null, null, null, null];

    function initialize() {
        WatchFace.initialize();
    }

    function onLayout(dc as Dc) as Void {
        _w = dc.getWidth();
        _h = dc.getHeight();
        _cx = _w / 2;
        _cy = _h / 2;
        _k = _w / 1024.0;

        loadBackground();
        _hourHand = WatchUi.loadResource(Rez.Drawables.HourHand);
        _minuteHand = WatchUi.loadResource(Rez.Drawables.MinuteHand);
        _secondHand = WatchUi.loadResource(Rez.Drawables.SecondHand);
        // Garmin's Roboto Condensed system vector font, sized per screen.
        var dateSize = 32;
        var sunSize = 26;
        if (_w == 466) {
            dateSize = 33;
            sunSize = 27;
        } else if (_w == 416) {
            dateSize = 29;
            sunSize = 24;
        } else if (_w == 260) {
            dateSize = 18;
            sunSize = 15;
        } else if (_w == 280) {
            dateSize = 20;
            sunSize = 16;
        }
        _fDate = vectorFont(dateSize);
        _fSun = vectorFont(sunSize);

        try {
            _batteryId = new Complications.Id(Complications.COMPLICATION_TYPE_BATTERY);
            _sunriseId = new Complications.Id(Complications.COMPLICATION_TYPE_SUNRISE);
            _sunsetId = new Complications.Id(Complications.COMPLICATION_TYPE_SUNSET);
        } catch (ex instanceof Lang.Exception) {
        }

        loadWatchFaceConfig();
        buildCache();
    }

    // ------------------------------------------------------------ cache

    // Load only the background variant selected by the 24-hour ring setting.
    function loadBackground() as Void {
        try {
            if (_ringMode == RING_OFF) {
                _bg = WatchUi.loadResource(Rez.Drawables.FaceBaseRingOff);
            } else {
                _bg = WatchUi.loadResource(Rez.Drawables.FaceBase);
            }
        } catch (ex instanceof Lang.Exception) {
            _bg = WatchUi.loadResource(Rez.Drawables.FaceBase);
        }
        _cacheDirty = true;
    }

    function buildCache() as Void {
        _cache = null;
        try {
            _cache = Graphics.createBufferedBitmap({
                :width => _w,
                :height => _h
            });
        } catch (ex instanceof Lang.Exception) {
            _cache = null;
        }
        _cacheDirty = true;
    }

    // Static layer of drawFace(): the artwork, the three text fields and the
    // hour + minute hands, which only change once a minute.
    function drawCacheContent(dc as Dc, ct) as Void {
        if (_bg != null) {
            dc.drawBitmap(0, 0, _bg);
        }
        drawDateSlot(dc);
        drawSubdialSlot(dc);
        drawSunSlot(dc);
        drawSlowHands(dc, ct);
    }

    function rebuildCache(ct) as Void {
        _cacheDirty = false;
        if (_cache == null) {
            return;
        }
        var bmp = _cache.get();
        if (bmp == null) {
            return;
        }
        var dc = bmp.getDc();
        dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_BLACK);
        dc.clear();
        drawCacheContent(dc, ct);
    }

    // ------------------------------------------------- watch-face editor

    function loadWatchFaceConfig() as Void {
        var settings = null;
        // The on-device editor exists on fenix 8 and newer only.  On older
        // watches the symbol is missing, which try/catch cannot intercept,
        // so check for it and fall back to the default slots.
        if (Toybox.Application has :WatchFaceConfig) {
            try {
                settings = WatchFaceConfig.getSettings(null);
            } catch (ex instanceof Lang.Exception) {
            }
        }
        if (settings != null) {
            applyWatchFaceConfig(settings);
        } else {
            _slotSubId = _batteryId;
            subscribeActiveComplications();
        }
    }

    function applyWatchFaceConfig(settings) as Void {
        var dateId = null;
        var subId = null;
        var sunId = null;
        try {
            var refs = settings.complicationSettings as Array or Null;
            if (refs != null) {
                for (var i = 0; i < refs.size(); i++) {
                    var ref = refs[i];
                    var uid = ref.uniqueIdentifier;
                    var cid = ref.complicationId;
                    if (uid == null) {
                        continue;
                    }
                    if (uid == SLOT_DATE) {
                        dateId = cid;
                    } else if (uid == SLOT_SUBDIAL) {
                        subId = cid;
                    } else if (uid == SLOT_SUN) {
                        sunId = cid;
                    }
                }
            }
        } catch (ex instanceof Lang.Exception) {
        }

        _slotDateId = dateId;
        if (subId == null) {
            subId = _batteryId;
        }
        _slotSubId = subId;
        _slotSunId = sunId;
        subscribeActiveComplications();
        _cacheDirty = true;
        WatchUi.requestUpdate();
    }

    function subscribeActiveComplications() as Void {
        try {
            // Unsubscribe only the IDs we previously subscribed to.
            for (var i = 0; i < _subscribedIds.size(); i++) {
                Complications.unsubscribeFromUpdates(_subscribedIds[i]);
            }
            _subscribedIds = [];
            subscribeIfAvailable(_sunriseId);
            subscribeIfAvailable(_sunsetId);
            subscribeIfAvailable(_slotDateId);
            subscribeIfAvailable(_slotSubId);
            subscribeIfAvailable(_slotSunId);
            Complications.registerComplicationChangeCallback(method(:onCompChange));
        } catch (ex instanceof Lang.Exception) {
        }
    }

    function subscribeIfAvailable(id) as Void {
        if (id != null) {
            Complications.subscribeToUpdates(id);
            _subscribedIds.add(id);
        }
    }

    function slotBounds(slot as Number) as Array or Null {
        var r = null;
        if (slot == SLOT_DATE) {
            r = SLOT_DATE_RECT;
        } else if (slot == SLOT_SUBDIAL) {
            r = SLOT_SUBDIAL_RECT;
        } else if (slot == SLOT_SUN) {
            r = SLOT_SUN_RECT;
        }
        if (r == null) {
            return null;
        }
        return [Math.round(r[0] * _k).toNumber(), Math.round(r[1] * _k).toNumber(),
                Math.round(r[2] * _k).toNumber(), Math.round(r[3] * _k).toNumber()];
    }

    function getSlotAt(x as Number, y as Number) as Number or Null {
        if (inSlot(SLOT_DATE, x, y)) {
            return SLOT_DATE;
        }
        if (inSlot(SLOT_SUBDIAL, x, y)) {
            return SLOT_SUBDIAL;
        }
        if (inSlot(SLOT_SUN, x, y)) {
            return SLOT_SUN;
        }
        return null;
    }

    function inSlot(slot as Number, x as Number, y as Number) as Lang.Boolean {
        var r = slotBounds(slot);
        if (r == null) {
            return false;
        }
        return x >= r[0] and x < r[0] + r[2] and y >= r[1] and y < r[1] + r[3];
    }

    function makeSlotDrawable(slot) {
        var r = slotBounds(slot);
        if (r == null) {
            return null;
        }
        var drawable = new SlotHighlight({
            :x => r[0],
            :y => r[1],
            :width => r[2],
            :height => r[3]
        });
        var box = new Graphics.BoundingBox();
        box.addRectangle(r[0], r[1], r[2], r[3]);
        return new WatchUi.ComplicationDrawableRef({
            :drawable => drawable,
            :boundingBox => box
        });
    }

    function onShow() as Void {
        if (!_sleep) {
            startGestureWindow();
        }
        WatchUi.requestUpdate();
    }

    function onEnterSleep() as Void {
        _sleep = true;
        _cacheDirty = true;
        WatchUi.requestUpdate();
    }

    function onExitSleep() as Void {
        _sleep = false;
        startGestureWindow();
        _cacheDirty = true;
        WatchUi.requestUpdate();
    }

    // Throttle complication-driven cache rebuilds so a live heart-rate feed
    // can't rebuild the cache every second. A change is never dropped: it is
    // remembered in _compPending and applied by onUpdate() once the 10 s
    // window has passed (or at the next minute rebuild). The second hand is
    // drawn outside the cache and is unaffected by this throttle.
    function onCompChange(id as Complications.Id) as Void {
        _compPending = true;
        if (compThrottleOpen(System.getClockTime())) {
            WatchUi.requestUpdate();
        }
    }

    function compThrottleOpen(ct) as Boolean {
        var now = ct.hour * 3600 + ct.min * 60 + ct.sec;
        return (now - _lastCompUpdate >= 10) || (now < _lastCompUpdate);
    }

    function applyPendingComp(ct) as Void {
        if (_compPending and (_cacheDirty or compThrottleOpen(ct))) {
            _compPending = false;
            _cacheDirty = true;
            _lastCompUpdate = ct.hour * 3600 + ct.min * 60 + ct.sec;
        }
    }

    // Called at start, on phone settings changes and after the on-watch
    // settings menu: read the second-hand mode once (never from onUpdate).
    function onSettingsChanged() as Void {
        var mode = secondHandMode();
        if (mode != _secMode) {
            _cacheDirty = true;
            if (mode == SEC_MODE_GESTURE and !_sleep) {
                startGestureWindow();
            }
        }
        _secMode = mode;
        var ring = ringMode();
        if (ring != _ringMode) {
            _ringMode = ring;
            _cacheDirty = true;
            if (_bg != null) {
                loadBackground();
            }
        }
        WatchUi.requestUpdate();
    }

    function startGestureWindow() as Void {
        if (_w <= 280) {
            _gestureUntil = System.getTimer() + MIP_GESTURE_MS;
        }
    }

    function onUpdate(dc as Dc) as Void {
        var ct = System.getClockTime();
        // AMOLED displays (width > 280) always use the minimal burn-in-safe
        // layout when asleep, regardless of the requiresBurnInProtection flag.
        // This avoids the simulator/real-device burn-in guard blanking the
        // full artwork. MIP displays (260/280) keep the full face.
        if (_sleep and _w > 280) {
            drawSleepLayout(dc, ct);
            _lastMinute = ct.min;
            _lastSecond = ct.sec;
            return;
        }
        if (ct.min != _lastMinute) {
            _cacheDirty = true;
        }
        applyPendingComp(ct);
        if (_cache == null) {
            buildCache();
        }
        if (_cache == null) {
            dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_BLACK);
            dc.clear();
            drawFace(dc, ct);
        } else {
            if (_cacheDirty) {
                rebuildCache(ct);
            }
            dc.drawBitmap(0, 0, _cache);
            drawSecondHand(dc, ct);
        }

        _lastMinute = ct.min;
        _lastSecond = ct.sec;
    }

    // AMOLED burn-in-protected always-on layout: only the 12/3/6/9 markers
    // and thin hour/minute hands.  No artwork, cache, text or second hand;
    // the whole layout shifts a few pixels on a 7x7 grid every minute.
    function drawSleepLayout(dc as Dc, ct) as Void {
        dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_BLACK);
        dc.clear();
        var s = _w;
        var ox = (ct.min % 7) - 3;
        var oy = (Math.floor(ct.min / 7) % 7) - 3;
        var cx = _cx + ox;
        var cy = _cy + oy;

        dc.setColor(SLEEP_INK, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, cy - s * 0.32, _fDate, "12",
                    Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        dc.drawText(cx + s * 0.34, cy, _fDate, "3",
                    Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        dc.drawText(cx, cy + s * 0.32, _fDate, "6",
                    Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        dc.drawText(cx - s * 0.34, cy, _fDate, "9",
                    Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);

        var hourDeg = ((ct.hour % 12) + ct.min / 60.0) * 30.0;
        var minuteDeg = ct.min * 6.0;
        var hAng = hourDeg * Math.PI / 180.0;
        var mAng = minuteDeg * Math.PI / 180.0;
        dc.setPenWidth(2);
        dc.drawLine(cx, cy,
                    cx + Math.sin(hAng) * s * 0.24,
                    cy - Math.cos(hAng) * s * 0.24);
        dc.drawLine(cx, cy,
                    cx + Math.sin(mAng) * s * 0.37,
                    cy - Math.cos(mAng) * s * 0.37);
    }

    function drawFace(dc as Dc, ct) as Void {
        if (_bg != null) {
            dc.drawBitmap(0, 0, _bg);
        }

        drawDateSlot(dc);
        drawSubdialSlot(dc);
        drawSunSlot(dc);
        drawHands(dc, ct);
    }

    // In low-power mode Solar MIP displays call this every second.  Redraw
    // only the area covered by the previous and current second-hand positions
    // so "On" can keep the second hand ticking without a full-screen update.
    function onPartialUpdate(dc as Dc) as Void {
        if (!_sleep or _secMode != SEC_MODE_ON or !_partialUpdatesAllowed or _w > 280) {
            return;
        }
        var ct = System.getClockTime();
        var box = secondHandClip(ct.sec, _lastSecond);
        dc.setClip(box[0], box[1], box[2], box[3]);
        if (_cache != null) {
            dc.drawBitmap(0, 0, _cache);
            drawSecondHand(dc, ct);
        } else {
            drawFace(dc, ct);
        }
        dc.clearClip();
        _lastSecond = ct.sec;
    }

    function markPartialUpdatesExceeded() as Void {
        _partialUpdatesAllowed = false;
        WatchUi.requestUpdate();
    }

    // ---------------------------------------------------------------- text

    function drawDate(dc as Dc) as Void {
        var info = Time.Gregorian.info(Time.now(), Time.FORMAT_SHORT);
        var wd = info.day_of_week as Number;
        var txt = weekdayAbbr(wd) + " " + (info.day as Number).toString();
        dc.setColor(faceInk(), Graphics.COLOR_TRANSPARENT);
        dc.drawText(Math.round(DATE_X * _k),
                    Math.round(DATE_Y * _k),
                    _fDate, txt,
                    Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
    }

    function drawSunReadout(dc as Dc) as Void {
        dc.setColor(faceInk(), Graphics.COLOR_TRANSPARENT);
        dc.drawText(Math.round(SUN_X * _k),
                    Math.round(SUN_Y * _k),
                    _fSun, sunReadout(),
                    Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
    }

    // ------------------------------------------------- configurable slots

    function drawDateSlot(dc as Dc) as Void {
        if (_slotDateId == null or
            _slotDateId.getType() == Complications.COMPLICATION_TYPE_WEEKDAY_MONTHDAY) {
            drawDate(dc);
            return;
        }
        var comp = getComplication(_slotDateId);
        var txt = fitTextCached(FIT_DATE, dc, complicationValue(_slotDateId, comp), _fDate, 182.94 * _k);
        dc.setColor(faceInk(), Graphics.COLOR_TRANSPARENT);
        dc.drawText(Math.round(DATE_X * _k),
                    Math.round(DATE_Y * _k),
                    _fDate, txt,
                    Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
    }

    function drawSubdialSlot(dc as Dc) as Void {
        if (_slotSubId == null) {
            return;
        }

        var comp = getComplication(_slotSubId);
        var label = complicationLabel(comp);
        var value = complicationValue(_slotSubId, comp);

        // Same style as the sunrise readout, as two centred rows: the
        // complication name on the first row and its value below it.
        dc.setColor(faceInk(), Graphics.COLOR_TRANSPARENT);
        if (label.length() > 0) {
            var l = fitTextCached(FIT_SUB_LABEL, dc, label, _fSun, 368.1 * _k);
            dc.drawText(Math.round(SUBDIAL_X * _k),
                        Math.round(SUBDIAL_LABEL_Y * _k),
                        _fSun, l,
                        Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        }
        var v = fitTextCached(FIT_SUB_VALUE, dc, value, _fSun, 368.1 * _k);
        dc.drawText(Math.round(SUBDIAL_X * _k),
                    Math.round(SUBDIAL_VALUE_Y * _k),
                    _fSun, v,
                    Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
    }

    function drawSunSlot(dc as Dc) as Void {
        if (_slotSunId == null) {
            drawSunReadout(dc);
            return;
        }
        var t = _slotSunId.getType();
        if (t == Complications.COMPLICATION_TYPE_SUNRISE or
            t == Complications.COMPLICATION_TYPE_SUNSET) {
            drawSunReadout(dc);
            return;
        }

        var comp = getComplication(_slotSunId);
        var label = complicationLabel(comp);
        var value = complicationValue(_slotSunId, comp);
        var txt = value;
        if (label.length() > 0) {
            txt = label + " " + value;
        }
        txt = fitTextCached(FIT_SUN, dc, txt, _fSun, 368.1 * _k);
        dc.setColor(faceInk(), Graphics.COLOR_TRANSPARENT);
        dc.drawText(Math.round(SUN_X * _k),
                    Math.round(SUN_Y * _k),
                    _fSun, txt,
                    Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
    }

    function fillDesignRect(dc as Dc, x as Numeric, y as Numeric, w as Numeric, h as Numeric) as Void {
        dc.fillRectangle(Math.round(x * _k), Math.round(y * _k),
                         Math.max(1, Math.round(w * _k)),
                         Math.max(1, Math.round(h * _k)));
    }

    function faceInk() as Number {
        return _w <= 280 ? MIP_FACE_INK : FACE_INK;
    }

    function faceBg() as Number {
        return _w <= 280 ? MIP_FACE_BG : FACE_BG;
    }

    // Garmin's own Roboto Condensed Bold vector font.  Keep a built-in
    // fallback so an unavailable font can never crash the face.
    function vectorFont(size as Number) {
        try {
            var f = Graphics.getVectorFont({
                :face => ["RobotoCondensedBold", "RobotoCondensedRegular"],
                :size => size
            });
            if (f != null) {
                return f;
            }
        } catch (ex instanceof Lang.Exception) {
        }
        return Graphics.FONT_SYSTEM_XTINY;
    }

    function fitTextCached(slot as Number, dc as Dc, text as String, font,
                           maxWidth as Number) as String {
        var previous = _fitInput[slot];
        if (previous != null and previous.equals(text)) {
            return _fitOutput[slot] as String;
        }
        var fitted = fitText(dc, text, font, maxWidth);
        _fitInput[slot] = text;
        _fitOutput[slot] = fitted;
        return fitted;
    }

    function fitText(dc as Dc, text as String, font, maxWidth as Number) as String {
        var t = text.toUpper();
        while (t.length() > 1 and dc.getTextWidthInPixels(t, font) > maxWidth) {
            t = t.substring(0, t.length() - 1);
        }
        return t;
    }

    function getComplication(id) {
        try {
            return Complications.getComplication(id);
        } catch (ex instanceof Lang.Exception) {
            return null;
        }
    }

    function complicationLabel(comp) as String {
        if (comp == null) {
            return "";
        }
        try {
            var label = comp.shortLabel;
            if (label == null) {
                label = comp.longLabel;
            }
            if (label == null) {
                return "";
            }
            return (label as String).toUpper();
        } catch (ex instanceof Lang.Exception) {
            return "";
        }
    }

    function complicationValue(id, comp) as String {
        if (comp == null) {
            return "--";
        }
        try {
            var v = comp.value;
            if (v == null) {
                return "--";
            }
            var t = id.getType();
            if (v instanceof Lang.String) {
                return (v as String).toUpper();
            }
            if (t == Complications.COMPLICATION_TYPE_SUNRISE or
                t == Complications.COMPLICATION_TYPE_SUNSET) {
                return secsHm(v.toNumber());
            }
            if (t == Complications.COMPLICATION_TYPE_BATTERY) {
                return Math.round(v).toString() + "%";
            }
            return v.toString().toUpper();
        } catch (ex instanceof Lang.Exception) {
            return "--";
        }
    }

    // --------------------------------------------------------------- hands

    // Hour and minute hands are baked into the cached layer and therefore
    // rotated at minute resolution only.
    function drawSlowHands(dc as Dc, ct) as Void {
        var hourDeg = ((ct.hour % 12) + ct.min / 60.0) * 30.0;
        var minuteDeg = ct.min * 6.0;

        drawRotatedHand(dc, _hourHand,
                         _hourHand.getWidth() / 2.0, _hourHand.getHeight() / 2.0,
                         hourDeg - HOUR_BASE_ANGLE);
        drawRotatedHand(dc, _minuteHand,
                         _minuteHand.getWidth() / 2.0, _minuteHand.getHeight() / 2.0,
                         minuteDeg - MINUTE_BASE_ANGLE);
    }

    function drawSecondHand(dc as Dc, ct) as Void {
        if (secondHandVisible()) {
            drawRotatedHand(dc, _secondHand,
                             _secondHand.getWidth() / 2.0, _secondHand.getHeight() / 2.0,
                             ct.sec * 6.0 - SECOND_BASE_ANGLE);
        }
    }

    function drawHands(dc as Dc, ct) as Void {
        drawSlowHands(dc, ct);
        drawSecondHand(dc, ct);
    }

    // Rotate a hand bitmap about its pivot (measured inside the crop) and
    // place that pivot at the centre of the dial.
    function drawRotatedHand(dc as Dc, bmp, anchorX, anchorY, deltaDeg) as Void {
        var xform = new Graphics.AffineTransform();
        xform.rotate(deltaDeg * Math.PI / 180.0);
        xform.translate(-anchorX, -anchorY);
        dc.drawBitmap2(_cx, _cy, bmp, {
            :transform => xform,
            :filterMode => Graphics.FILTER_MODE_BILINEAR
        });
    }

    function secondHandVisible() as Lang.Boolean {
        if (_secMode == SEC_MODE_OFF) {
            return false;
        }
        if (_secMode == SEC_MODE_GESTURE) {
            return !_sleep and (_w > 280 or System.getTimer() < _gestureUntil);
        }
        // On: normal while awake; during low power only supported MIP devices
        // can keep partial updates running.
        return !_sleep or (_partialUpdatesAllowed and _w <= 280);
    }

    // Tight screen-space clip covering the previous and next second-hand
    // position.  Fractions were measured from the actual second-hand alpha.
    function secondHandClip(sec as Number, previousSec as Number) as Array {
        var side = _secondHand.getWidth();
        var left = -0.49 * side;
        var right = 0.14 * side;
        var top = -0.04 * side;
        var bottom = 0.03 * side;
        var minX = _w + 0.0;
        var minY = _h + 0.0;
        var maxX = 0.0;
        var maxY = 0.0;
        var secs = [sec];
        if (previousSec >= 0) {
            secs.add(previousSec);
        }
        for (var k = 0; k < secs.size(); k++) {
            var a = (secs[k] * 6.0 - SECOND_BASE_ANGLE) * Math.PI / 180.0;
            var cs = Math.cos(a);
            var sn = Math.sin(a);
            var xs = [left, right, right, left];
            var ys = [top, top, bottom, bottom];
            for (var i = 0; i < 4; i++) {
                var x = _cx + xs[i] * cs - ys[i] * sn;
                var y = _cy + xs[i] * sn + ys[i] * cs;
                if (x < minX) { minX = x; }
                if (x > maxX) { maxX = x; }
                if (y < minY) { minY = y; }
                if (y > maxY) { maxY = y; }
            }
        }
        var x0 = Math.floor(minX).toNumber() - 2;
        var y0 = Math.floor(minY).toNumber() - 2;
        var x1 = Math.ceil(maxX).toNumber() + 2;
        var y1 = Math.ceil(maxY).toNumber() + 2;
        if (x0 < 0) { x0 = 0; }
        if (y0 < 0) { y0 = 0; }
        if (x1 > _w) { x1 = _w; }
        if (y1 > _h) { y1 = _h; }
        if (x1 <= x0 or y1 <= y0) {
            return [0, 0, 1, 1];
        }
        return [x0, y0, x1 - x0 + 1, y1 - y0 + 1];
    }

    // ------------------------------------------------------------- helpers

    function weekdayAbbr(d as Number) as String {
        if (d < 1 or d > 7) {
            return "";
        }
        return WEEKDAYS[d];
    }

    function pad2(v as Number) as String {
        if (v < 10) {
            return "0" + v.toString();
        }
        return v.toString();
    }

    // "SUNSET 16:53" / "SUNRISE 06:12" — whichever event comes next.
    // A readable placeholder is used when the complication has no value yet.
    function sunReadout() as String {
        var sunS = sunSecs(_sunriseId);
        var setS = sunSecs(_sunsetId);
        if (sunS == null and setS == null) {
            return "SUNSET --:--";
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
        var hh = Math.floor(secs / 3600) as Number;
        var mm = Math.floor((secs - hh * 3600) / 60) as Number;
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

}
