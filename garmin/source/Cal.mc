import Toybox.Lang;
import Toybox.Time;
import Toybox.Time.Gregorian;

// Datumsrechnung in ganzen Tagen seit 1970-01-01 (wie in der Handy-App, Schlüssel "JJJJ-MM-TT")
module Cal {
    function fromCivil(y, m, d) {
        y = m <= 2 ? y - 1 : y;
        var era = (y >= 0 ? y : y - 399) / 400;
        var yoe = y - era * 400;
        var doy = (153 * (m > 2 ? m - 3 : m + 9) + 2) / 5 + d - 1;
        var doe = yoe * 365 + yoe / 4 - yoe / 100 + doy;
        return era * 146097 + doe - 719468;
    }

    function toCivil(z) {
        z = z + 719468;
        var era = (z >= 0 ? z : z - 146096) / 146097;
        var doe = z - era * 146097;
        var yoe = (doe - doe / 1460 + doe / 36524 - doe / 146096) / 365;
        var y = yoe + era * 400;
        var doy = doe - (365 * yoe + yoe / 4 - yoe / 100);
        var mp = (5 * doy + 2) / 153;
        var d = doy - (153 * mp + 2) / 5 + 1;
        var m = mp < 10 ? mp + 3 : mp - 9;
        return [m <= 2 ? y + 1 : y, m, d];
    }

    // 0 = Sonntag … 6 = Samstag
    function weekday(z) {
        var w = (z + 4) % 7;
        return w < 0 ? w + 7 : w;
    }

    function key(z) {
        var c = toCivil(z);
        return c[0].format("%04d") + "-" + c[1].format("%02d") + "-" + c[2].format("%02d");
    }

    function parse(k) {
        if (k == null || !(k instanceof String) || k.length() < 10) { return null; }
        return fromCivil(k.substring(0, 4).toNumber(), k.substring(5, 7).toNumber(), k.substring(8, 10).toNumber());
    }

    function now() {
        return Gregorian.info(Time.now(), Time.FORMAT_SHORT);
    }

    function today() {
        var i = now();
        return fromCivil(i.year, i.month, i.day);
    }

    function hour() {
        return now().hour;
    }

    function month() {
        return now().month;
    }

    function nowT() {
        var i = now();
        return i.hour.format("%02d") + ":" + i.min.format("%02d");
    }

    function nowMs() {
        return Time.now().value().toLong() * 1000l;
    }

    function daysInMonth(y, m) {
        var ny = m == 12 ? y + 1 : y;
        var nm = m == 12 ? 1 : m + 1;
        return fromCivil(ny, nm, 1) - fromCivil(y, m, 1);
    }

    function addMonths(z, n) {
        var c = toCivil(z);
        var m0 = c[1] - 1 + n;
        var y = c[0] + (m0 >= 0 ? m0 / 12 : (m0 - 11) / 12);
        var m = m0 - (y - c[0]) * 12 + 1;
        var d = c[2];
        var last = daysInMonth(y, m);
        if (d > last) { d = last; }
        return fromCivil(y, m, d);
    }

    // Nächste Fälligkeit nach dem Abhaken (wie nextDue in der Handy-App)
    function nextDue(from, t) {
        var n = t["n"] == null ? 1 : t["n"];
        if (t["anchor"] != null) {
            var mon = from - (weekday(from) + 6) % 7;
            return mon + 7 * n + (t["anchor"] + 6) % 7;
        }
        if ("m".equals(t["u"])) { return addMonths(from, n); }
        return from + 7 * n;
    }

    function shortDate(z) {
        var c = toCivil(z);
        var wd = ["So", "Mo", "Di", "Mi", "Do", "Fr", "Sa"];
        return wd[weekday(z)] + " " + c[2] + "." + c[1] + ".";
    }
}
