import Toybox.Lang;

// Public API facade. It selects the API generation, applies the configured
// fallback chain and returns normalized data to the UI layer.
class TurnosApiRouter {
  var _loginCb as Method or Null = null;
  var _loginMode as Number = ApiConfig.MODE_AUTO;

  var _workCb as Method or Null = null;
  var _workLastOk as Boolean = false;
  var _workLastData as Lang.Object or Null = null;
  var _workLastCode as Number = 0;
  var _workLastKind as String = "";
  var _workLastMsg as String = "";
  var _workHadEmptySuccess as Boolean = false;

  function login(callback as Method) as Void {
    _loginCb = callback;
    _loginMode = ApiConfig.mode();
    if (_loginMode == ApiConfig.MODE_MOBILE) {
      TurnosApiMobile.login(callback);
      return;
    }
    TurnosApiV2.login(method(:afterLoginV2));
  }

  function afterLoginV2(args as Lang.Array) as Void {
    var cb = _loginCb;
    _loginCb = null;
    if (cb == null) {
      return;
    }
    var ok = args[0] as Boolean;
    var kind = args[3] as String;
    if (ok) {
      cb.invoke(args);
      return;
    }
    if (_loginMode == ApiConfig.MODE_AUTO && shouldFallback(kind) &&
        !HttpSupport.isOffline(args[2] as Number)) {
      TurnosApiMobile.login(cb);
      return;
    }
    cb.invoke(args);
  }

  function shouldFallback(kind as String) as Boolean {
    return kind.equals(HttpSupport.KIND_NOT_FOUND) ||
      kind.equals(HttpSupport.KIND_NETWORK) ||
      kind.equals(HttpSupport.KIND_SERVER) ||
      kind.equals(HttpSupport.KIND_PARSE);
  }

  function fetchWorkouts(callback as Method) as Void {
    _workCb = callback;
    _workLastOk = false;
    _workLastData = null;
    _workLastCode = 0;
    _workLastKind = "";
    _workLastMsg = "";
    _workHadEmptySuccess = false;
    var mode = ApiConfig.mode();
    if (mode == ApiConfig.MODE_TRAINING) {
      TurnosApiV2.fetchTraining(callback);
      return;
    }
    if (mode == ApiConfig.MODE_ENTRENAMIENTO) {
      TurnosApiLegacyWeb.fetchPrograms(callback);
      return;
    }
    if (mode == ApiConfig.MODE_MOBILE) {
      TurnosApiMobile.fetchPrograms(callback);
      return;
    }
    if (!SessionStore.hasToken()) {
      // The v2 login was not available for this gym; go straight to pwa3.
      TurnosApiMobile.fetchPrograms(callback);
      return;
    }
    TurnosApiV2.fetchTraining(method(:afterWorkoutsV2));
  }

  function afterWorkoutsV2(args as Lang.Array) as Void {
    if (hasItems(args)) {
      finishWorkouts(args);
      return;
    }
    if (HttpSupport.isOffline(args[2] as Number)) {
      rememberWorkouts(args);
      finishWorkouts(args);
      return;
    }
    var kind = args[3] as String;
    if (kind.equals(HttpSupport.KIND_AUTH)) {
      if (SessionStore.hasMobileSession()) {
        rememberWorkouts(args);
        TurnosApiMobile.fetchPrograms(method(:afterWorkoutsMobile));
      } else {
        finishWorkouts(args);
      }
      return;
    }
    rememberWorkouts(args);
    TurnosApiLegacyWeb.fetchPrograms(method(:afterWorkoutsLegacy));
  }

  function afterWorkoutsLegacy(args as Lang.Array) as Void {
    if (hasItems(args)) {
      finishWorkouts(args);
      return;
    }
    if (HttpSupport.isOffline(args[2] as Number)) {
      rememberWorkouts(args);
      finishWorkouts(args);
      return;
    }
    var kind = args[3] as String;
    if (kind.equals(HttpSupport.KIND_AUTH)) {
      if (SessionStore.hasMobileSession()) {
        rememberWorkouts(args);
        TurnosApiMobile.fetchPrograms(method(:afterWorkoutsMobile));
      } else {
        finishWorkouts(args);
      }
      return;
    }
    rememberWorkouts(args);
    TurnosApiMobile.fetchPrograms(method(:afterWorkoutsMobile));
  }

  function afterWorkoutsMobile(args as Lang.Array) as Void {
    if (hasItems(args)) {
      finishWorkouts(args);
      return;
    }
    rememberWorkouts(args);
    finishWorkouts(args);
  }

  function hasItems(args as Lang.Array) as Boolean {
    if (!(args[0] as Boolean)) {
      return false;
    }
    var data = args[1];
    return data instanceof Lang.Array && (data as Lang.Array).size() > 0;
  }

  function rememberWorkouts(args as Lang.Array) as Void {
    _workLastOk = args[0] as Boolean;
    _workLastData = args[1];
    _workLastCode = args[2] as Number;
    _workLastKind = args[3] as String;
    _workLastMsg = args[4] as String;
    if (_workLastOk) {
      _workHadEmptySuccess = true;
    }
  }

  function finishWorkouts(args as Lang.Array) as Void {
    var cb = _workCb;
    _workCb = null;
    if (cb == null) {
      return;
    }
    if (args[0] as Boolean) {
      cb.invoke(args);
      return;
    }
    if (_workHadEmptySuccess) {
      cb.invoke([true, [] as Lang.Array, _workLastCode, HttpSupport.KIND_OK, ""] as Lang.Array);
      return;
    }
    cb.invoke([
      _workLastOk,
      _workLastData,
      _workLastCode,
      _workLastKind,
      _workLastMsg
    ] as Lang.Array);
  }

  function fetchTrainings(workout as Lang.Dictionary, callback as Method) as Void {
    var kind = HttpSupport.stringField(workout, "kind");
    if (kind.equals("v2")) {
      TurnosApiV2.fetchPlan(workout, callback);
      return;
    }
    if (kind.equals("ent")) {
      TurnosApiLegacyWeb.fetchList(workout, callback);
      return;
    }
    if (kind.equals("mobile")) {
      TurnosApiMobile.fetchList(workout, callback);
      return;
    }
    var mode = ApiConfig.mode();
    if (mode == ApiConfig.MODE_TRAINING) {
      TurnosApiV2.fetchPlan(workout, callback);
    } else if (mode == ApiConfig.MODE_ENTRENAMIENTO) {
      TurnosApiLegacyWeb.fetchList(workout, callback);
    } else {
      TurnosApiMobile.fetchList(workout, callback);
    }
  }

  function fetchDetail(training as Lang.Dictionary, callback as Method) as Void {
    var kind = HttpSupport.stringField(training, "kind");
    if (kind.equals("v2")) {
      TurnosApiV2.fetchDetail(training, callback);
      return;
    }
    if (kind.equals("ent")) {
      TurnosApiLegacyWeb.fetchDetail(training, callback);
      return;
    }
    if (kind.equals("mobile")) {
      TurnosApiMobile.fetchDetail(training, callback);
      return;
    }
    var mode = ApiConfig.mode();
    if (mode == ApiConfig.MODE_TRAINING) {
      TurnosApiV2.fetchDetail(training, callback);
    } else if (mode == ApiConfig.MODE_ENTRENAMIENTO) {
      TurnosApiLegacyWeb.fetchDetail(training, callback);
    } else {
      TurnosApiMobile.fetchDetail(training, callback);
    }
  }

  // Only the new API can store results.
  function markDone(training as Lang.Dictionary, callback as Method) as Void {
    TurnosApiV2.markDone(training, callback);
  }

  function searchCompanies(query as String, callback as Method) as Void {
    DirectoryApi.search(query, callback);
  }
}

module TurnosApi {
  var _router as TurnosApiRouter or Null = null;

  function router() as TurnosApiRouter {
    if (_router == null) {
      _router = new TurnosApiRouter();
    }
    return _router;
  }

  function login(callback as Method) as Void {
    router().login(callback);
  }

  function fetchWorkouts(callback as Method) as Void {
    router().fetchWorkouts(callback);
  }

  function fetchTrainings(workout as Lang.Dictionary, callback as Method) as Void {
    router().fetchTrainings(workout, callback);
  }

  function fetchDetail(training as Lang.Dictionary, callback as Method) as Void {
    router().fetchDetail(training, callback);
  }

  function markDone(training as Lang.Dictionary, callback as Method) as Void {
    router().markDone(training, callback);
  }

  function searchCompanies(query as String, callback as Method) as Void {
    router().searchCompanies(query, callback);
  }
}
