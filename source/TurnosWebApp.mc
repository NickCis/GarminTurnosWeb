import Toybox.Application;
import Toybox.Lang;
import Toybox.WatchUi;

class TurnosWebApp extends Application.AppBase {

  function initialize() {
    AppBase.initialize();
  }

  function onStart(state as Dictionary or Null) as Void {
  }

  function onStop(state as Dictionary or Null) as Void {
    CompanySearch.stop();
  }

  function onSettingsChanged() as Void {
    // Credentials and the API mode live in app settings. Any change invalidates
    // the current session and the cached payloads. Do not auto-login here:
    // changing a setting must not replace the screen the user is editing.
    SessionStore.clearSession();
    CacheStore.clearAllData();
    AppState.resetLists();
    ItemListFactory.reset();
    UiState.resetError();
    UiState.clearBanner();
    try {
      var cur = WatchUi.getCurrentView();
      if (cur instanceof Lang.Array && (cur as Lang.Array).size() > 0) {
        var first = (cur as Lang.Array)[0];
        if (first instanceof ConfigureView) {
          (first as ConfigureView).refresh();
        }
      }
    } catch (ex) {
    }
    WatchUi.requestUpdate();
  }

  function getInitialView() {
    if (!Credentials.hasAll()) {
      var v1 = new ConfigureView();
      return [ v1, new ConfigureDelegate(v1) ];
    }
    if (!SessionStore.hasSession()) {
      var cached = CacheStore.getPanel();
      if (cached == null || cached.size() == 0) {
        var v2 = new ConfigureView();
        return [ v2, new ConfigureDelegate(v2) ];
      }
    }
    return [ new WorkoutsView(), new WorkoutsDelegate() ];
  }
}
