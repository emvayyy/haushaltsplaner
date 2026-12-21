import Toybox.Application;
import Toybox.Application.Storage;
import Toybox.Attention;
import Toybox.Background;
import Toybox.Communications;
import Toybox.Lang;
import Toybox.Math;
import Toybox.System;
import Toybox.Time;
import Toybox.Timer;
import Toybox.WatchUi;

// Daten laden und schreiben. Die Handy-App legt unter watch/ eine kompakte Kopie der
// Aufgaben an; dazu kommen die Häkchen, Lüften-Timer und Katzenklo-Tausch von heute.
class Model {
    const DB = "https://haushaltsplaner-102ae-default-rtdb.europe-west1.firebasedatabase.app/households/";
    hidden var NAMES_DEFAULT = { "a" => "Marv", "b" => "Kathi" };
    hidden var STEPS = ["watch", "checks", "air", "kloOwner"];

    // Zustand: :nocode, :loading, :ok, :nophone, :error, :nowatch
    var state = :loading;
    var watch = null;      // watch/ (Aufgaben, Namen, Fälligkeiten)
    var checks = {};       // checks/<heute>
    var air = {};          // air/<heute>
    var kloOwn = null;     // kloOwner/<heute>
    var dk = null;         // heutiger Schlüssel
    var day = 0;           // heute in Tagen
    var pages = [];        // Seiten: { :k => :sum|:air|:daily|:hh|:who, :id => …, :sec => … }
    var sessionDone = {};  // HH-Aufgaben, die in dieser Sitzung auf der Uhr abgehakt wurden: id -> { lid, prev }
    var msg = null;        // kurze Meldung unten (z. B. Fehler beim Speichern)
    var msgUntil = 0;

    hidden var code = "";
    hidden var step = 0;
    hidden var busy = false;
    hidden var writes = 0;
    hidden var timer = null;
    hidden var ticks = 0;
    hidden var finished = {};

    function initialize() {
        reload();
        timer = new Timer.Timer();
        timer.start(method(:tick), 1000, true);
    }

    function stop() {
        if (timer != null) { timer.stop(); }
    }

    function reload() {
        var c = Application.Properties.getValue("code");
        code = c == null ? "" : c.toString();
        // Leerzeichen und ein eingefügter Einladungslink werden toleriert
        var h = code.find("#");
        if (h != null) { code = code.substring(h + 1, code.length()); }
        code = trim(code);
        watch = Storage.getValue("watch");
        day = Cal.today();
        dk = Cal.key(day);
        if (code.length() < 20) { state = :nocode; buildPages(); return; }
        state = :loading;
        buildPages();
        refresh();
    }

    hidden function trim(s) {
        var chars = s.toCharArray(), out = "";
        for (var i = 0; i < chars.size(); i++) {
            var ch = chars[i];
            if (ch != ' ' && ch != '\n' && ch != '\t' && ch != '/') { out = out + ch.toString(); }
        }
        return out;
    }

    function who() {
        return Storage.getValue("me");
    }

    function setMe(w) {
        Storage.setValue("me", w);
        buildPages();
    }

    function name(w) {
        if (w == null) { return "–"; }
        if (watch != null && watch["names"] != null && watch["names"][w] != null) { return watch["names"][w]; }
        return NAMES_DEFAULT[w];
    }

    // ---------- Laden ----------
    function refresh() {
        if (busy || writes > 0 || code.length() < 20) { return; }
        if (!System.getDeviceSettings().phoneConnected) {
            state = :nophone; buildPages(); WatchUi.requestUpdate(); return;
        }
        busy = true;
        step = 0;
        day = Cal.today();
        dk = Cal.key(day);
        fetchStep();
    }

    hidden function fetchStep() {
        var path = step == 0 ? "" : "/" + STEPS[step];
        var eq = step == 0 ? "watch" : dk;
        Communications.makeWebRequest(DB + code + path + ".json",
            { "orderBy" => "\"$key\"", "equalTo" => "\"" + eq + "\"" },
            { :method => Communications.HTTP_REQUEST_METHOD_GET,
              :responseType => Communications.HTTP_RESPONSE_CONTENT_TYPE_JSON },
            method(:onData));
    }

    function onData(rc, data) {
        if (rc != 200 || !(data instanceof Dictionary)) {
            busy = false;
            state = rc == Communications.BLE_CONNECTION_UNAVAILABLE || rc == Communications.BLE_HOST_TIMEOUT ? :nophone : :error;
            if (watch != null) { buildPages(); }
            WatchUi.requestUpdate();
            return;
        }
        var key = step == 0 ? "watch" : dk;
        var v = data[key];
        if (step == 0) {
            watch = v;
            if (v != null) { Storage.setValue("watch", v); }
        } else if (step == 1) {
            checks = v instanceof Dictionary ? v : {};
        } else if (step == 2) {
            air = v instanceof Dictionary ? v : {};
        } else {
            kloOwn = v instanceof String ? v : null;
        }
        step++;
        if (step < STEPS.size()) { fetchStep(); return; }
        busy = false;
        state = watch == null ? :nowatch : :ok;
        finishExpiredRuns();
        buildPages();
        WatchUi.requestUpdate();
    }

    // ---------- Schreiben (mehrere Pfade auf einmal, wie Firebase update) ----------
    function patch(body) {
        writes++;
        Communications.makeWebRequest(DB + code + ".json?x-http-method-override=PATCH", body,
            { :method => Communications.HTTP_REQUEST_METHOD_POST,
              :headers => { "Content-Type" => Communications.REQUEST_CONTENT_TYPE_JSON },
              :responseType => Communications.HTTP_RESPONSE_CONTENT_TYPE_JSON },
            method(:onWritten));
    }

    function onWritten(rc, data) {
        writes--;
        if (rc != 200) {
            flash(rc < 0 ? "Keine Verbindung zum Handy" : "Nicht gespeichert (" + rc + ")");
            if (writes == 0) { refresh(); }
        }
        WatchUi.requestUpdate();
    }

    function flash(t) {
        msg = t;
        msgUntil = Time.now().value() + 4;
        WatchUi.requestUpdate();
    }

    // ---------- Abfragen für die Anzeige ----------
    function daily() { return watch == null || watch["daily"] == null ? [] : watch["daily"]; }
    function airTasks() { return watch == null || watch["air"] == null ? [] : watch["air"]; }
    function hhMap() { return watch == null || watch["hh"] == null ? {} : watch["hh"]; }
    function findIn(arr, id) {
        for (var i = 0; i < arr.size(); i++) { if (id.equals(arr[i]["id"])) { return arr[i]; } }
        return null;
    }

    function isWinter() {
        var m = Cal.month();
        return m >= 10 || m <= 4;
    }

    function airMin() {
        var t = null;
        if (Toybox has :Weather) {
            var c = Toybox.Weather.getCurrentConditions();
            if (c != null) { t = c.temperature; }
        }
        if (t != null && t < 5) { return 5; }
        return 10;
    }

    function kloOwner() {
        if (kloOwn != null) { return kloOwn; }
        if (watch == null || watch["klo"] == null) { return null; }
        var wd = Cal.weekday(day);
        var k = watch["klo"];
        if (contains(k["a"], wd)) { return "a"; }
        if (contains(k["b"], wd)) { return "b"; }
        return null;
    }

    hidden function contains(arr, v) {
        if (arr == null) { return false; }
        for (var i = 0; i < arr.size(); i++) { if (arr[i] == v) { return true; } }
        return false;
    }

    // Zustand einer Haushaltsaufgabe: { :due (Tage), :owner, :days, :late, :isDue, :done }
    function hhState(id) {
        var t = hhMap()[id];
        if (t == null) { return null; }
        var due = Cal.parse(t["due"]);
        if (due == null) { due = day; }
        var days = due - day;
        var grace = t["grace"] == null ? 0 : t["grace"];
        var done = t["done"] == true;
        return { :due => due, :owner => t["owner"], :days => days, :late => !done && days < -grace,
                 :isDue => !done && days <= 0, :done => done };
    }

    function run(id) {
        var r = air[id];
        return r instanceof Dictionary && r["start"] != null ? r : null;
    }

    function runEnd(r) {
        var min = r["min"] == null ? 10 : r["min"];
        return r["start"].toLong() + min.toLong() * 60000l;
    }

    // ---------- Seiten ----------
    function buildPages() {
        var p = [{ :k => :sum }];
        if (state == :ok || ((state == :nophone || state == :error) && watch != null)) {
            if (who() == null) { pages = [{ :k => :who }]; return; }
            if (isWinter()) {
                var a = airTasks();
                for (var i = 0; i < a.size(); i++) { p.add({ :k => :air, :id => a[i]["id"], :sec => "Querlüften" }); }
            }
            // fällige Haushaltsaufgaben (auch überfällige), danach die Katzen, dann alles Weitere
            var hh = hhMap(), ids = hh.keys(), due = [], later = [];
            for (var i = 0; i < ids.size(); i++) {
                var s = hhState(ids[i]);
                if (s == null) { continue; }
                if (sessionDone[ids[i]] != null || s[:isDue]) { due.add([ids[i], s[:days], hh[ids[i]]["i"]]); }
                else if (!s[:done]) { later.add([ids[i], s[:days], hh[ids[i]]["i"]]); }
            }
            sortBy(due); sortBy(later);
            for (var i = 0; i < due.size(); i++) { p.add({ :k => :hh, :id => due[i][0], :sec => "Haushalt" }); }
            var d = daily();
            for (var pass = 0; pass < 2; pass++) {   // Katzenklo zuerst, wie in der Handy-App
                for (var i = 0; i < d.size(); i++) {
                    var isKlo = d[i]["klo"] == true;
                    if ((pass == 0) == isKlo) { p.add({ :k => :daily, :id => d[i]["id"], :sec => "Katzen" }); }
                }
            }
            for (var i = 0; i < later.size(); i++) { p.add({ :k => :hh, :id => later[i][0], :sec => "Demnächst" }); }
        }
        pages = p;
    }

    hidden function sortBy(arr) {   // nach Tagen bis fällig, dann Reihenfolge der Handy-App
        for (var i = 1; i < arr.size(); i++) {
            var x = arr[i], j = i - 1;
            while (j >= 0 && (arr[j][1] > x[1] || (arr[j][1] == x[1] && arr[j][2] > x[2]))) { arr[j + 1] = arr[j]; j--; }
            arr[j + 1] = x;
        }
    }

    function isOpen(pg) {
        var k = pg[:k], id = pg[:id];
        if (k == :daily || k == :air) { return checks[id] == null; }
        if (k == :hh) { var s = hhState(id); return s != null && s[:isDue] && sessionDone[id] == null; }
        return false;
    }

    // offene Aufgaben heute (ohne "Demnächst"), davon für mich
    function counts() {
        var total = 0, open = 0, mine = 0, m = who();
        for (var i = 1; i < pages.size(); i++) {
            var pg = pages[i];
            if ("Demnächst".equals(pg[:sec])) { continue; }
            total++;
            if (isOpen(pg)) {
                open++;
                var o = pg[:k] == :hh ? hhState(pg[:id])[:owner] : (pg[:k] == :daily && findIn(daily(), pg[:id])["klo"] == true ? kloOwner() : null);
                if (o != null && o.equals(m)) { mine++; }
            }
        }
        return [total, open, mine];
    }

    // ---------- Aktionen ----------
    function toggleDaily(id) {
        if (checks[id] != null) {
            checks.remove(id);
            patch({ "checks/" + dk + "/" + id => null });
        } else {
            var c = { "by" => who(), "at" => Cal.nowT(), "ts" => Cal.nowMs() };
            checks[id] = c;
            patch({ "checks/" + dk + "/" + id => c });
        }
    }

    function airTap(id) {
        var r = run(id);
        if (checks[id] != null) { toggleDaily(id); return; }
        if (r != null) { finishRun(id, r, false); return; }
        var min = airMin();
        var start = Cal.nowMs();
        var nr = { "start" => start, "by" => who(), "min" => min, "dev" => "uhr", "devTimer" => true };
        air[id] = nr;
        patch({ "air/" + dk + "/" + id => nr });
        Storage.setValue("myRun", dk + "/" + id);
        try {
            Background.registerForTemporalEvent(new Time.Moment(Time.now().value() + min * 60));
        } catch (e) {}
    }

    function finishRun(id, r, alarm) {
        var c = checks[id] != null ? checks[id] : { "by" => r["by"], "at" => Cal.nowT(), "ts" => Cal.nowMs() };
        checks[id] = c;
        air.remove(id);
        patch({ "checks/" + dk + "/" + id => c, "air/" + dk + "/" + id => null });
        var mine = (dk + "/" + id).equals(Storage.getValue("myRun"));
        if (mine) {
            Storage.deleteValue("myRun");
            try { Background.deleteTemporalEvent(); } catch (e) {}
        }
        if (alarm && mine) { ring(); flash("Lüften fertig: Fenster schließen"); }
    }

    hidden function finishExpiredRuns() {
        var ids = air.keys(), now = Cal.nowMs();
        for (var i = 0; i < ids.size(); i++) {
            var r = run(ids[i]);
            if (r != null && now >= runEnd(r) && finished[ids[i]] == null) {
                finished[ids[i]] = true;
                finishRun(ids[i], r, now - runEnd(r) < 60000l);
            }
        }
    }

    function ring() {
        if (Attention has :vibrate) {
            Attention.vibrate([new Attention.VibeProfile(100, 500), new Attention.VibeProfile(0, 250),
                               new Attention.VibeProfile(100, 500), new Attention.VibeProfile(0, 250),
                               new Attention.VibeProfile(100, 800)]);
        }
        if (Attention has :playTone) { Attention.playTone(Attention.TONE_ALARM); }
    }

    function hhDone(id) {
        var t = hhMap()[id], s = hhState(id);
        if (t == null || s == null || s[:done]) { return; }
        var lid = Time.now().value().format("%x") + (Math.rand() % 46656).format("%x");
        var prev = { "due" => Cal.key(s[:due]), "owner" => s[:owner] };
        var owner = s[:owner];
        var flip = t["fixed"] == true ? owner : ("a".equals(owner) ? "b" : "a");   // feste Zuständigkeit wechselt nicht
        var next;
        if (t["once"] == true) { next = { "due" => prev["due"], "owner" => owner, "done" => true }; }
        else { next = { "due" => Cal.key(Cal.nextDue(day, t)), "owner" => flip }; }
        var body = {
            "hh/" + id + "/log/" + lid => { "date" => dk, "at" => Cal.nowT(), "ts" => Cal.nowMs(), "by" => who(), "owner" => owner, "prev" => prev },
            "hh/" + id + "/next" => next,
            "watch/hh/" + id + "/due" => next["due"],
            "watch/hh/" + id + "/owner" => next["owner"]
        };
        if (next["done"] == true) { body["watch/hh/" + id + "/done"] = true; t["done"] = true; }
        t["due"] = next["due"]; t["owner"] = next["owner"];
        sessionDone[id] = { :lid => lid, :prev => prev };
        patch(body);
    }

    function hhUndo(id) {
        var t = hhMap()[id], sd = sessionDone[id];
        if (t == null || sd == null) { return; }
        var prev = sd[:prev];
        patch({ "hh/" + id + "/log/" + sd[:lid] => null, "hh/" + id + "/next" => prev,
                "watch/hh/" + id + "/due" => prev["due"], "watch/hh/" + id + "/owner" => prev["owner"],
                "watch/hh/" + id + "/done" => null });
        t["due"] = prev["due"]; t["owner"] = prev["owner"]; t.remove("done");
        sessionDone.remove(id);
    }

    // ---------- Takt: Countdown, abgelaufene Timer, alle 30 s neu laden ----------
    function tick() as Void {
        ticks++;
        var running = air.size() > 0;
        if (running) { finishExpiredRuns(); }
        if (msg != null && Time.now().value() > msgUntil) { msg = null; WatchUi.requestUpdate(); }
        if (ticks % 30 == 0) {
            if (Cal.today() != day && state == :ok) { sessionDone = {}; }
            refresh();
        }
        if (running) { WatchUi.requestUpdate(); }
    }
}
