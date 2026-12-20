import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Time;
import Toybox.WatchUi;

// Eine Aufgabe pro Bildschirm, groß zum Antippen; Wischen hoch/runter blättert.
class HausView extends WatchUi.View {
    // Farben wie das dunkle Farbschema der Handy-App, Akzent Salbei
    const BG = 0x000000;
    const CARD = 0x1A1D23;
    const LINE = 0x2A2E37;
    const INK = 0xEEF0F4;
    const MUTE = 0x959CAB;
    const ACC = 0x6CC495;
    const OK = 0x43C891;
    const WARN = 0xFF8A5C;
    const COL_A = 0x5B95F5;
    const COL_B = 0xF0739F;

    var model;
    var page = 0;
    var whoSel = 0;      // Auswahl auf der Personen-Seite (Tasten hoch/runter, Start)
    hidden var lastKey = null;

    function initialize(m) {
        View.initialize();
        model = m;
    }

    function cur() {
        if (page >= model.pages.size()) { page = model.pages.size() - 1; }
        if (page < 0) { page = 0; }
        return model.pages[page];
    }

    // Nach dem Neuaufbau der Seiten auf derselben Aufgabe bleiben
    function keepPosition() {
        if (lastKey == null) { return; }
        for (var i = 0; i < model.pages.size(); i++) {
            if (pageKey(model.pages[i]).equals(lastKey)) { page = i; return; }
        }
    }

    function pageKey(pg) {
        return pg[:k].toString() + "/" + (pg[:id] == null ? "" : pg[:id]);
    }

    function go(n) {
        var np = page + n;
        if (np < 0 || np >= model.pages.size()) { return false; }
        page = np;
        lastKey = pageKey(cur());
        WatchUi.requestUpdate();
        return true;
    }

    function firstOpen() {
        for (var i = 1; i < model.pages.size(); i++) {
            if (model.isOpen(model.pages[i])) { page = i; lastKey = pageKey(cur()); return; }
        }
        if (model.pages.size() > 1) { page = 1; lastKey = pageKey(cur()); }
    }

    function ownerColor(w) {
        if ("a".equals(w)) { return COL_A; }
        if ("b".equals(w)) { return COL_B; }
        return MUTE;
    }

    function onUpdate(dc) {
        keepPosition();
        var w = dc.getWidth(), h = dc.getHeight();
        dc.setColor(INK, BG);
        dc.clear();
        var pg = cur();
        var k = pg[:k];
        if (k == :who) { drawWho(dc, w, h); }
        else if (k == :sum) { drawSum(dc, w, h); }
        else if (k == :air) { drawAir(dc, w, h, pg); }
        else if (k == :daily) { drawDaily(dc, w, h, pg); }
        else { drawHH(dc, w, h, pg); }
        drawPager(dc, w, h);
        if (model.msg != null) {
            dc.setColor(WARN, Graphics.COLOR_TRANSPARENT);
            dc.drawText(w / 2, h * 0.88, Graphics.FONT_XTINY, model.msg, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        }
    }

    // ---------- Bausteine ----------
    hidden function label(dc, w, h, text, color) {
        dc.setColor(color, Graphics.COLOR_TRANSPARENT);
        dc.drawText(w / 2, h * 0.15, Graphics.FONT_XTINY, text, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
    }

    hidden function title(dc, w, h, text, color) {
        var aw = (w * 0.80).toNumber(), ah = (h * 0.24).toNumber();
        var fonts = [Graphics.FONT_LARGE, Graphics.FONT_MEDIUM, Graphics.FONT_SMALL];
        var s = null, f = Graphics.FONT_SMALL;
        for (var i = 0; i < fonts.size() && s == null; i++) {
            s = Graphics.fitTextToArea(text, fonts[i], aw, ah, false);
            f = fonts[i];
        }
        if (s == null) { s = Graphics.fitTextToArea(text, f, aw, ah, true); }
        dc.setColor(color, Graphics.COLOR_TRANSPARENT);
        dc.drawText(w / 2, h * 0.32, f, s, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
    }

    hidden function sub(dc, w, h, text, color) {
        dc.setColor(color, Graphics.COLOR_TRANSPARENT);
        dc.drawText(w / 2, h * 0.49, Graphics.FONT_SMALL, text, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
    }

    hidden function btnR(w) { return (w * 0.15).toNumber(); }

    // Großer runder Knopf: offen (Ring), erledigt (grün mit Haken), Start (Dreieck)
    hidden function button(dc, w, h, kind, color) {
        var cx = w / 2, cy = (h * 0.72).toNumber(), r = btnR(w);
        if (kind == :done) {
            dc.setColor(OK, Graphics.COLOR_TRANSPARENT);
            dc.fillCircle(cx, cy, r);
            check(dc, cx, cy, r, BG);
        } else if (kind == :play) {
            dc.setColor(color, Graphics.COLOR_TRANSPARENT);
            dc.fillCircle(cx, cy, r);
            var t = r * 0.45;
            dc.setColor(BG, Graphics.COLOR_TRANSPARENT);
            dc.fillPolygon([[cx - t * 0.7, cy - t], [cx - t * 0.7, cy + t], [cx + t, cy]]);
        } else {
            dc.setColor(color, Graphics.COLOR_TRANSPARENT);
            dc.setPenWidth((r * 0.12).toNumber() + 1);
            dc.drawCircle(cx, cy, r);
            dc.setPenWidth(1);
            check(dc, cx, cy, r, LINE);
        }
    }

    hidden function check(dc, cx, cy, r, color) {
        dc.setColor(color, Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth((r * 0.16).toNumber() + 1);
        var s = r * 0.42;
        dc.drawLine(cx - s, cy + s * 0.05, cx - s * 0.3, cy + s * 0.7);
        dc.drawLine(cx - s * 0.3, cy + s * 0.7, cx + s, cy - s * 0.6);
        dc.setPenWidth(1);
    }

    // Position in der Liste als kleiner Bogen am rechten Rand
    hidden function drawPager(dc, w, h) {
        var n = model.pages.size();
        if (n < 2) { return; }
        var r = w / 2 - 6, span = 50.0, seg = span / n;
        if (seg < 4) { seg = 4.0; }
        var top = span / 2, start = top - (span - seg) * page / (n - 1);
        dc.setPenWidth(5);
        dc.setColor(LINE, Graphics.COLOR_TRANSPARENT);
        dc.drawArc(w / 2, h / 2, r, Graphics.ARC_CLOCKWISE, top, -top);
        dc.setColor(ACC, Graphics.COLOR_TRANSPARENT);
        dc.drawArc(w / 2, h / 2, r, Graphics.ARC_CLOCKWISE, start, start - seg);
        dc.setPenWidth(1);
    }

    // ---------- Seiten ----------
    hidden function drawWho(dc, w, h) {
        dc.setColor(MUTE, Graphics.COLOR_TRANSPARENT);
        dc.drawText(w / 2, h * 0.17, Graphics.FONT_XTINY, "WER TRÄGT DIESE UHR?", Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        var bw = (w * 0.70).toNumber(), bh = (h * 0.27).toNumber(), x = (w - bw) / 2;
        var ys = [(h * 0.25).toNumber(), (h * 0.56).toNumber()], ws = ["a", "b"];
        for (var i = 0; i < 2; i++) {
            dc.setColor(ownerColor(ws[i]), Graphics.COLOR_TRANSPARENT);
            if (i == whoSel) {
                dc.fillRoundedRectangle(x, ys[i], bw, bh, bh / 3);
                dc.setColor(BG, Graphics.COLOR_TRANSPARENT);
            } else {
                dc.setPenWidth(3);
                dc.drawRoundedRectangle(x, ys[i], bw, bh, bh / 3);
                dc.setPenWidth(1);
            }
            dc.drawText(w / 2, ys[i] + bh / 2, Graphics.FONT_MEDIUM, model.name(ws[i]), Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        }
    }

    hidden function drawSum(dc, w, h) {
        var st = model.state;
        label(dc, w, h, "Heute", ACC);
        if (model.pages.size() < 2) {
            var t = st == :nocode ? "Haushalts-Code in der Garmin-Connect-App unter Einstellungen eintragen"
                : st == :nophone ? "Keine Verbindung zum Handy"
                : st == :nowatch ? "Haushaltsplaner einmal auf dem Handy öffnen"
                : st == :error ? "Laden fehlgeschlagen. Code prüfen."
                : "Lade …";
            var s = Graphics.fitTextToArea(t, Graphics.FONT_SMALL, (w * 0.78).toNumber(), (h * 0.5).toNumber(), true);
            dc.setColor(st == :loading ? MUTE : INK, Graphics.COLOR_TRANSPARENT);
            dc.drawText(w / 2, h / 2, Graphics.FONT_SMALL, s, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
            return;
        }
        var c = model.counts(), total = c[0], open = c[1], mine = c[2];
        var cx = w / 2, cy = (h * 0.47).toNumber(), r = (w * 0.22).toNumber();
        dc.setPenWidth((w * 0.035).toNumber());
        dc.setColor(LINE, Graphics.COLOR_TRANSPARENT);
        dc.drawCircle(cx, cy, r);
        var done = total - open;
        if (done > 0) {
            dc.setColor(open == 0 ? OK : ACC, Graphics.COLOR_TRANSPARENT);
            if (done >= total) { dc.drawCircle(cx, cy, r); }
            else { dc.drawArc(cx, cy, r, Graphics.ARC_CLOCKWISE, 90, 90 - 360.0 * done / total); }
        }
        dc.setPenWidth(1);
        dc.setColor(INK, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, cy, Graphics.FONT_NUMBER_MILD, open.toString(), Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        dc.setColor(MUTE, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, cy + r * 0.55, Graphics.FONT_XTINY, "offen", Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        var line = open == 0 ? "Alles erledigt" : mine == 0 ? "Für dich nichts offen" : mine.toString() + " für dich";
        dc.setColor(mine > 0 ? ownerColor(model.who()) : MUTE, Graphics.COLOR_TRANSPARENT);
        dc.drawText(w / 2, h * 0.80, Graphics.FONT_SMALL, line, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        if (st == :nophone || st == :error) {
            dc.setColor(WARN, Graphics.COLOR_TRANSPARENT);
            dc.drawText(w / 2, h * 0.89, Graphics.FONT_XTINY, st == :nophone ? "offline" : "nicht aktuell", Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        }
    }

    hidden function drawDaily(dc, w, h, pg) {
        var t = model.findIn(model.daily(), pg[:id]);
        if (t == null) { return; }
        var c = model.checks[pg[:id]];
        var owner = t["klo"] == true ? model.kloOwner() : null;
        var late = c == null && Cal.hour() >= t["due"];
        label(dc, w, h, pg[:sec], ACC);
        title(dc, w, h, t["t"], c != null ? MUTE : INK);
        if (c != null) { sub(dc, w, h, model.name(c["by"]) + " · " + c["at"], OK); button(dc, w, h, :done, OK); return; }
        if (late) { sub(dc, w, h, "überfällig", WARN); }
        else if (owner != null) { sub(dc, w, h, model.name(owner) + " ist dran", ownerColor(owner)); }
        else { sub(dc, w, h, "bis " + t["due"] + " Uhr", MUTE); }
        button(dc, w, h, :open, owner != null && owner.equals(model.who()) ? ownerColor(owner) : (late ? WARN : ACC));
    }

    hidden function drawAir(dc, w, h, pg) {
        var t = model.findIn(model.airTasks(), pg[:id]);
        if (t == null) { return; }
        var id = pg[:id], c = model.checks[id], r = model.run(id);
        label(dc, w, h, pg[:sec], ACC);
        if (c != null) {
            title(dc, w, h, t["t"], MUTE);
            sub(dc, w, h, model.name(c["by"]) + " · " + c["at"], OK);
            button(dc, w, h, :done, OK);
            return;
        }
        if (r != null) {
            var end = model.runEnd(r), left = end - Cal.nowMs();
            if (left < 0) { left = 0l; }
            var total = (r["min"] == null ? 10 : r["min"]) * 60000.0;
            var frac = left / total;
            dc.setPenWidth((w * 0.03).toNumber());
            dc.setColor(LINE, Graphics.COLOR_TRANSPARENT);
            dc.drawCircle(w / 2, h / 2, w / 2 - 14);
            if (frac > 0.003) {
                dc.setColor(ownerColor(r["by"]), Graphics.COLOR_TRANSPARENT);
                dc.drawArc(w / 2, h / 2, w / 2 - 14, Graphics.ARC_CLOCKWISE, 90, 90 - 360.0 * frac);
            }
            dc.setPenWidth(1);
            var secs = ((left + 999) / 1000).toNumber();
            dc.setColor(INK, Graphics.COLOR_TRANSPARENT);
            dc.drawText(w / 2, h * 0.47, Graphics.FONT_NUMBER_MEDIUM, (secs / 60).toString() + ":" + (secs % 60).format("%02d"), Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
            dc.setColor(MUTE, Graphics.COLOR_TRANSPARENT);
            dc.drawText(w / 2, h * 0.26, Graphics.FONT_SMALL, t["t"], Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
            dc.drawText(w / 2, h * 0.70, Graphics.FONT_XTINY, "Tippen: Fenster zu", Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
            return;
        }
        var late = Cal.hour() >= t["due"];
        title(dc, w, h, t["t"], INK);
        sub(dc, w, h, (late ? "überfällig · " : "") + model.airMin() + " Min", late ? WARN : MUTE);
        button(dc, w, h, :play, late ? WARN : ACC);
    }

    hidden function drawHH(dc, w, h, pg) {
        var id = pg[:id], t = model.hhMap()[id], s = model.hhState(id);
        if (t == null || s == null) { return; }
        var cat = t["cat"] == null ? "" : t["cat"];
        label(dc, w, h, pg[:sec].equals("Demnächst") ? "Demnächst · " + cat : cat, ACC);
        if (model.sessionDone[id] != null) {
            title(dc, w, h, t["t"], MUTE);
            sub(dc, w, h, s[:done] ? "erledigt" : "wieder " + Cal.shortDate(s[:due]), OK);
            button(dc, w, h, :done, OK);
            return;
        }
        title(dc, w, h, t["t"], INK);
        var d = s[:days];
        var when = d < 0 ? "seit " + (-d) + (d == -1 ? " Tag" : " Tagen") : d == 0 ? "heute" : d == 1 ? "morgen" : d < 14 ? "in " + d + " Tagen" : "ab " + Cal.shortDate(s[:due]);
        var owner = s[:owner];
        sub(dc, w, h, model.name(owner) + " · " + when, s[:late] ? WARN : ownerColor(owner));
        var mine = owner != null && owner.equals(model.who());
        button(dc, w, h, :open, s[:late] ? WARN : (mine ? ownerColor(owner) : (s[:isDue] ? ACC : LINE)));
    }
}
