import Toybox.Application;
import Toybox.Background;
import Toybox.Lang;
import Toybox.System;
import Toybox.Time;
import Toybox.WatchUi;

// Haushaltsplaner für die Uhr: dieselben Daten wie die Handy-App (Firebase),
// Abfragen laufen über die Garmin-Connect-App auf dem Handy.
(:background)
class HausApp extends Application.AppBase {
    var model = null;

    function initialize() {
        AppBase.initialize();
    }

    function getInitialView() {
        model = new Model();
        var view = new HausView(model);
        return [view, new HausDelegate(model, view)];
    }

    function onStop(state) {
        if (model != null) { model.stop(); }
    }

    function onSettingsChanged() {
        if (model != null) { model.reload(); }
        WatchUi.requestUpdate();
    }

    // Lüften-Timer läuft weiter, auch wenn die App geschlossen wurde
    function getServiceDelegate() {
        return [new HausService()];
    }
}

(:background)
class HausService extends System.ServiceDelegate {
    function initialize() {
        ServiceDelegate.initialize();
    }

    function onTemporalEvent() {
        if (Background has :requestApplicationWake) {
            Background.requestApplicationWake("Lüften fertig. Fenster schließen.");
        }
        Background.exit(null);
    }
}
