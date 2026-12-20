import Toybox.Lang;
import Toybox.System;
import Toybox.WatchUi;

// Wischen/Tasten hoch und runter blättern, Tippen oder Start-Taste hakt ab bzw. startet den Timer.
// Halten der Menütaste (UP lang): Person neu wählen.
class HausDelegate extends WatchUi.BehaviorDelegate {
    var model;
    var view;

    function initialize(m, v) {
        BehaviorDelegate.initialize();
        model = m;
        view = v;
    }

    function onNextPage() { return isWho() ? moveWho() : view.go(1); }
    function onPreviousPage() { return isWho() ? moveWho() : view.go(-1); }

    hidden function isWho() { return view.cur()[:k] == :who; }

    hidden function moveWho() {
        view.whoSel = 1 - view.whoSel;
        WatchUi.requestUpdate();
        return true;
    }

    hidden function pickWho(w) {
        model.setMe(w);
        view.page = 0;
        WatchUi.requestUpdate();
    }

    function onTap(evt) {
        var pg = view.cur();
        if (pg[:k] == :who) {
            var y = evt.getCoordinates()[1];
            pickWho(y < System.getDeviceSettings().screenHeight / 2 ? "a" : "b");
            return true;
        }
        act();
        return true;
    }

    function onSelect() {
        var pg = view.cur();
        if (pg[:k] == :who) { pickWho(view.whoSel == 0 ? "a" : "b"); return true; }
        act();
        return true;
    }

    function onMenu() {
        if (model.who() != null) {
            WatchUi.pushView(new WatchUi.Confirmation("Person neu wählen?"), new WhoConfirm(model), WatchUi.SLIDE_IMMEDIATE);
        }
        return true;
    }

    hidden function act() {
        var pg = view.cur(), k = pg[:k], id = pg[:id];
        if (k == :sum) {
            if (model.pages.size() > 1) { view.firstOpen(); } else { model.reload(); }
        } else if (k == :daily) {
            model.toggleDaily(id);
        } else if (k == :air) {
            model.airTap(id);
        } else if (k == :hh) {
            if (model.sessionDone[id] != null) { model.hhUndo(id); }
            else {
                var s = model.hhState(id);
                if (s == null || s[:done]) { return; }
                if (s[:isDue]) { model.hhDone(id); }
                else {
                    WatchUi.pushView(new WatchUi.Confirmation("Jetzt schon erledigt?"), new HHConfirm(model, id), WatchUi.SLIDE_IMMEDIATE);
                    return;
                }
            }
        }
        WatchUi.requestUpdate();
    }
}

class HHConfirm extends WatchUi.ConfirmationDelegate {
    var model;
    var id;
    function initialize(m, i) { ConfirmationDelegate.initialize(); model = m; id = i; }
    function onResponse(r) {
        if (r == WatchUi.CONFIRM_YES) { model.hhDone(id); }
        WatchUi.requestUpdate();
        return true;
    }
}

class WhoConfirm extends WatchUi.ConfirmationDelegate {
    var model;
    function initialize(m) { ConfirmationDelegate.initialize(); model = m; }
    function onResponse(r) {
        if (r == WatchUi.CONFIRM_YES) { Toybox.Application.Storage.deleteValue("me"); model.buildPages(); }
        WatchUi.requestUpdate();
        return true;
    }
}
