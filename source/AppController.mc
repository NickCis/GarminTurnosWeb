import Toybox.Graphics;
import Toybox.Lang;
import Toybox.WatchUi;

module AppController {
  const SCREEN_NONE = 0;
  const SCREEN_WORKOUTS = 1;
  const SCREEN_TRAININGS = 2;
  const SCREEN_DETAIL = 3;

  var currentScreen as Number = SCREEN_NONE;
  var _flows as FlowCoordinator or Null = null;

  function flows() as FlowCoordinator {
    if (_flows == null) {
      _flows = new FlowCoordinator();
    }
    return _flows;
  }

  function setScreen(screen as Number) as Void {
    currentScreen = screen;
  }

  function isV2Workout() as Boolean {
    if (AppState.selectedWorkout == null) {
      return false;
    }
    return HttpSupport.stringField(AppState.selectedWorkout, "kind").equals("v2");
  }

  function canMarkDone() as Boolean {
    var training = AppState.selectedTraining;
    return training != null && !UiState.loading && UiState.error == null &&
      HttpSupport.stringField(training, "kind").equals("v2");
  }

  function refreshCurrent() as Void {
    if (currentScreen == SCREEN_WORKOUTS) {
      flows().startWorkouts(true);
    } else if (currentScreen == SCREEN_TRAININGS) {
      if (AppState.selectedWeek >= 0) {
        flows().refreshWeekSessions();
      } else if (isV2Workout()) {
        flows().refreshWeeks();
      } else {
        flows().openTrainings(true);
      }
    } else if (currentScreen == SCREEN_DETAIL) {
      flows().refreshDetail();
    }
  }

  function relogin() as Void {
    SessionStore.clearSession();
    UiState.resetError();
    UiState.clearBanner();
    if (!Credentials.hasAll()) {
      ConfigureFlow.showIntro(WatchUi.SLIDE_IMMEDIATE);
      return;
    }
    loginFromConfigure();
  }

  function cycleApiMode() as Void {
    CompanySearch.stop();
    ApiConfig.setMode(ApiConfig.nextMode(ApiConfig.mode()));
    SessionStore.clearSession();
    CacheStore.clearAllData();
    AppState.resetLists();
    UiState.resetError();
    UiState.clearBanner();
    ItemListFactory.reset();
    if (Credentials.hasAll()) {
      loginFromConfigure();
    } else {
      ConfigureFlow.showIntro(WatchUi.SLIDE_IMMEDIATE);
    }
  }

  function logout() as Void {
    CompanySearch.stop();
    SessionStore.clearSession();
    CacheStore.clearAllData();
    Credentials.clearStored();
    AppState.resetLists();
    ItemListFactory.reset();
    UiState.setLoading(false);
    UiState.resetError();
    ConfigureFlow.showIntro(WatchUi.SLIDE_IMMEDIATE);
  }

  function openMainAfterLogin() as Void {
    AppState.resetLists();
    ItemListFactory.reset();
    WatchUi.switchToView(new WorkoutsView(), new WorkoutsDelegate(), WatchUi.SLIDE_LEFT);
  }

  function loginFromConfigure() as Void {
    flows().loginFromConfigure();
  }

  function showAppMenu() as Void {
    if (UiState.loading) {
      return;
    }
    var menu = new AppMenu(ApiConfig.modeLabel(ApiConfig.mode()));
    WatchUi.pushView(menu, new AppMenuDelegate(), WatchUi.SLIDE_UP);
  }
}

class FlowCoordinator {
  const NOTICE_MS = 4000;
  var _markingDone as Boolean = false;

  function loginFromConfigure() as Void {
    CompanySearch.stop();
    if (!Credentials.hasAll()) {
      UiState.setError(L10n.t(Rez.Strings.ErrorMissingCredentials));
      WatchUi.requestUpdate();
      return;
    }
    UiState.setLoading(true);
    UiState.resetError();
    WatchUi.switchToView(new WorkoutsView(), new WorkoutsBootstrapDelegate(), WatchUi.SLIDE_LEFT);
    TurnosApi.login(method(:afterConfigureLogin));
  }

  function afterConfigureLogin(args as Lang.Array) as Void {
    if (!handleLoginResult(args)) {
      WatchUi.requestUpdate();
      return;
    }
    AppController.openMainAfterLogin();
  }

  function startWorkouts(forceRefresh as Boolean) as Void {
    AppController.setScreen(AppController.SCREEN_WORKOUTS);
    var cached = CacheStore.getPanel();
    if (!SessionStore.hasSession()) {
      if (cached != null && cached.size() > 0) {
        AppState.workouts = AppState.workoutsWithCleanLabels(cached);
        UiState.setStale(L10n.t(Rez.Strings.StatusAuthCache));
        ItemListFactory.openWorkoutsList();
        WatchUi.requestUpdate();
      } else {
        UiState.setError(L10n.t(Rez.Strings.ErrorNoSession));
        WatchUi.requestUpdate();
      }
      return;
    }
    if (cached != null && cached.size() > 0) {
      AppState.workouts = AppState.workoutsWithCleanLabels(cached);
      UiState.setReady(true);
      ItemListFactory.openWorkoutsList();
      UiState.beginRefresh();
      WatchUi.requestUpdate();
      fetchWorkouts();
      return;
    }
    AppState.workouts = [] as Lang.Array;
    UiState.setLoading(true);
    WatchUi.requestUpdate();
    fetchWorkouts();
  }

  // Reopens the training that was on screen when the app closed, with the usual
  // screens below it for Back. Needs everything cached; returns false otherwise.
  function resumeTraining() as Boolean {
    var saved = ResumeStore.load();
    if (saved == null) {
      return false;
    }
    var wid = AppState.dictString(saved, "workout");
    var tid = AppState.dictString(saved, "training");
    var panel = CacheStore.getPanel();
    var trainings = CacheStore.getTrainings(wid);
    if (panel == null || trainings == null || CacheStore.getPlani(tid) == null) {
      return false;
    }
    var workouts = AppState.workoutsWithCleanLabels(panel);
    var widx = -1;
    for (var i = 0; i < workouts.size(); i++) {
      if (AppState.workoutId(workouts[i] as Lang.Dictionary).equals(wid)) {
        widx = i;
        break;
      }
    }
    var tidx = -1;
    for (var j = 0; j < trainings.size(); j++) {
      var t = trainings[j] as Lang.Dictionary;
      if (AppState.trainingId(t).equals(tid) &&
          AppState.dictString(t, "semana").equals(AppState.dictString(saved, "week")) &&
          AppState.dictString(t, "dia").equals(AppState.dictString(saved, "day"))) {
        tidx = j;
        break;
      }
    }
    if (widx < 0 || tidx < 0) {
      return false;
    }
    AppState.workouts = workouts;
    AppState.trainings = trainings;
    AppState.selectedWorkout = workouts[widx] as Lang.Dictionary;
    AppState.selectedTraining = trainings[tidx] as Lang.Dictionary;
    UiState.setReady(true);
    ItemListFactory.openWorkoutsList();
    ItemListFactory.focusWorkout(widx);
    if (AppController.isV2Workout()) {
      ItemListFactory.pushWeeksMenu();
      var week = AppState.trainingWeek(AppState.selectedTraining);
      ItemListFactory.focusWeek(week);
      AppState.selectedWeek = week;
      ItemListFactory.pushWeekSessions(week);
    } else {
      ItemListFactory.pushTrainingsList();
    }
    ItemListFactory.focusTraining(tidx);
    openDetail(false);
    var scroll = HttpSupport.numberField(saved, "scroll");
    if (scroll != null) {
      AppState.scrollOffset = scroll;
    }
    return true;
  }

  function openTrainings(forceRefresh as Boolean) as Void {
    AppController.setScreen(AppController.SCREEN_TRAININGS);
    if (AppState.selectedWorkout == null) {
      return;
    }
    var wid = AppState.workoutId(AppState.selectedWorkout);
    var cached = CacheStore.getTrainings(wid);
    var isV2 = AppController.isV2Workout();
    AppState.selectedWeek = -2;
    if (!SessionStore.hasSession()) {
      if (cached != null && cached.size() > 0) {
        AppState.trainings = cached;
        UiState.setStale(L10n.t(Rez.Strings.StatusAuthCache));
        if (isV2) {
          ItemListFactory.refreshWeeksMenu();
        } else {
          ItemListFactory.refreshTrainingsList();
        }
        WatchUi.requestUpdate();
      } else {
        UiState.setError(L10n.t(Rez.Strings.ErrorNoSession));
        WatchUi.requestUpdate();
      }
      return;
    }
    if (cached != null && cached.size() > 0) {
      AppState.trainings = cached;
      UiState.setReady(true);
      if (isV2) {
        UiState.beginRefresh();
        ItemListFactory.refreshWeeksMenu();
      } else {
        ItemListFactory.refreshTrainingsList();
        UiState.beginRefresh();
      }
      WatchUi.requestUpdate();
      fetchTrainings();
      return;
    }
    AppState.trainings = [] as Lang.Array;
    AppState.selectedTraining = null;
    if (isV2) {
      if (ItemListFactory.hasWeeksMenu()) {
        UiState.beginRefresh();
        WatchUi.requestUpdate();
      } else {
        UiState.setLoading(true);
        ItemListFactory.pushTrainingsLoading();
        WatchUi.requestUpdate();
      }
    } else if (ItemListFactory.hasTrainingsList()) {
      UiState.beginRefresh();
      WatchUi.requestUpdate();
    } else {
      UiState.setLoading(true);
      ItemListFactory.pushTrainingsLoading();
      WatchUi.requestUpdate();
    }
    fetchTrainings();
  }

  function openWeek(week as Number) as Void {
    AppController.setScreen(AppController.SCREEN_TRAININGS);
    AppState.selectedWeek = week;
    UiState.setReady(true);
    ItemListFactory.pushWeekSessions(week);
    WatchUi.requestUpdate();
  }

  function refreshWeeks() as Void {
    AppController.setScreen(AppController.SCREEN_TRAININGS);
    AppState.selectedWeek = -2;
    UiState.beginRefresh();
    ItemListFactory.refreshWeeksMenu();
    WatchUi.requestUpdate();
    fetchTrainings();
  }

  function refreshWeekSessions() as Void {
    if (AppState.selectedWeek < 0) {
      return;
    }
    AppController.setScreen(AppController.SCREEN_TRAININGS);
    UiState.beginRefresh();
    WatchUi.requestUpdate();
    fetchTrainings();
  }

  function openDetail(forceRefresh as Boolean) as Void {
    AppController.setScreen(AppController.SCREEN_DETAIL);
    if (AppState.selectedTraining == null) {
      return;
    }
    UiState.clearNotice();
    // Also saved here because onStop() does not run after a crash.
    ResumeStore.save();
    var tid = AppState.trainingId(AppState.selectedTraining);
    var cached = CacheStore.getPlani(tid);
    if (!SessionStore.hasSession()) {
      if (cached != null) {
        applyDetail(cached);
        var offlineDetail = new TrainingDetailView();
        WatchUi.pushView(
          offlineDetail,
          new TrainingDetailDelegate(offlineDetail),
          WatchUi.SLIDE_LEFT
        );
        UiState.setStale(L10n.t(Rez.Strings.StatusAuthCache));
        WatchUi.requestUpdate();
      } else {
        UiState.setError(L10n.t(Rez.Strings.ErrorNoSession));
        WatchUi.requestUpdate();
      }
      return;
    }
    if (cached != null) {
      applyDetail(cached);
      var detailView = new TrainingDetailView();
      WatchUi.pushView(detailView, new TrainingDetailDelegate(detailView), WatchUi.SLIDE_LEFT);
      UiState.beginRefresh();
      WatchUi.requestUpdate();
      fetchDetail();
      return;
    }
    AppState.detailTitle = "";
    AppState.detailBody = "";
    AppState.detailLines = [] as Lang.Array;
    AppState.scrollOffset = 0;
    var detail = new TrainingDetailView();
    WatchUi.pushView(detail, new TrainingDetailDelegate(detail), WatchUi.SLIDE_LEFT);
    UiState.setLoading(true);
    WatchUi.requestUpdate();
    fetchDetail();
  }

  function refreshDetail() as Void {
    AppController.setScreen(AppController.SCREEN_DETAIL);
    if (AppState.selectedTraining == null) {
      return;
    }
    if (!SessionStore.hasSession()) {
      if (AppState.detailBody.length() > 0) {
        UiState.setStale(L10n.t(Rez.Strings.StatusAuthCache));
      } else {
        UiState.setError(L10n.t(Rez.Strings.ErrorNoSession));
      }
      WatchUi.requestUpdate();
      return;
    }
    UiState.beginRefresh();
    WatchUi.requestUpdate();
    fetchDetail();
  }

  function handleLoginResult(args as Lang.Array) as Boolean {
    var ok = args[0] as Boolean;
    var code = args[2] as Number;
    var kind = args[3] as String;
    var msg = args[4] as String;
    if (!ok) {
      UiState.setError(loginErrorFor(kind, code, msg));
      WatchUi.requestUpdate();
      return false;
    }
    UiState.setReady(false);
    return true;
  }

  function loginErrorFor(kind as String, code as Number, msg as String) as String {
    if (kind.equals(HttpSupport.KIND_NO_PHONE)) {
      return L10n.t(Rez.Strings.ErrorNoPhone);
    }
    if (kind.equals(HttpSupport.KIND_NETWORK)) {
      return L10n.tf(Rez.Strings.ErrorNetwork, [
        HttpDebug.communicationsErrorLabel(code)
      ] as Lang.Array);
    }
    if (kind.equals(HttpSupport.KIND_AUTH)) {
      if (msg.length() > 0) {
        return L10n.tf(Rez.Strings.ErrorAuthDetail, [msg] as Lang.Array);
      }
      return L10n.t(Rez.Strings.ErrorAuth);
    }
    if (kind.equals(HttpSupport.KIND_NOT_FOUND)) {
      return L10n.t(Rez.Strings.ErrorNotAvailable);
    }
    if (kind.equals(HttpSupport.KIND_SERVER)) {
      return L10n.tf(Rez.Strings.ErrorServer, [code.toString()] as Lang.Array);
    }
    if (kind.equals(HttpSupport.KIND_PARSE)) {
      return L10n.t(Rez.Strings.ErrorInvalidResponse);
    }
    if (kind.equals(HttpSupport.KIND_API)) {
      if (msg.length() > 0) {
        return L10n.tf(Rez.Strings.ErrorLoginFailed, [msg] as Lang.Array);
      }
      return L10n.t(Rez.Strings.ErrorAuth);
    }
    return L10n.tf(Rez.Strings.ErrorLoginHttp, [code.toString()] as Lang.Array);
  }

  function errorFor(kind as String, code as Number, msg as String) as String {
    if (kind.equals(HttpSupport.KIND_NO_PHONE)) {
      return L10n.t(Rez.Strings.ErrorNoPhone);
    }
    if (kind.equals(HttpSupport.KIND_NETWORK)) {
      return L10n.tf(Rez.Strings.ErrorNetwork, [
        HttpDebug.communicationsErrorLabel(code)
      ] as Lang.Array);
    }
    if (kind.equals(HttpSupport.KIND_AUTH)) {
      return L10n.t(Rez.Strings.ErrorSessionExpired);
    }
    if (kind.equals(HttpSupport.KIND_NOT_FOUND)) {
      return L10n.t(Rez.Strings.ErrorNotAvailable);
    }
    if (kind.equals(HttpSupport.KIND_SERVER)) {
      return L10n.tf(Rez.Strings.ErrorServer, [code.toString()] as Lang.Array);
    }
    if (kind.equals(HttpSupport.KIND_API)) {
      if (msg.length() > 0) {
        return msg;
      }
      return L10n.t(Rez.Strings.ErrorApi);
    }
    if (kind.equals(HttpSupport.KIND_PARSE)) {
      return L10n.t(Rez.Strings.ErrorInvalidResponse);
    }
    return L10n.tf(Rez.Strings.ErrorDataHttp, [code.toString()] as Lang.Array);
  }

  function bannerFor(kind as String, code as Number, msg as String) as String {
    if (kind.equals(HttpSupport.KIND_NO_PHONE)) {
      return L10n.t(Rez.Strings.StatusNoPhoneCache);
    }
    if (kind.equals(HttpSupport.KIND_AUTH)) {
      return L10n.t(Rez.Strings.StatusAuthCache);
    }
    if (kind.equals(HttpSupport.KIND_NETWORK)) {
      return L10n.t(Rez.Strings.StatusOfflineCache);
    }
    return L10n.t(Rez.Strings.StatusStaleCache);
  }

  function fetchWorkouts() as Void {
    TurnosApi.fetchWorkouts(method(:afterWorkouts));
  }

  function afterWorkouts(args as Lang.Array) as Void {
    var ok = args[0] as Boolean;
    var code = args[2] as Number;
    var kind = args[3] as String;
    var msg = args[4] as String;
    var workouts = null;
    if (ok && args[1] instanceof Lang.Array) {
      workouts = AppState.workoutsWithCleanLabels(args[1] as Lang.Array);
    }
    var onWorkouts = AppController.currentScreen == AppController.SCREEN_WORKOUTS ||
      AppController.currentScreen == AppController.SCREEN_NONE;
    if (workouts != null) {
      var saved = CacheStore.savePanel(workouts);
      AppState.workouts = workouts;
      if (saved && workouts.size() > 0) {
        CacheStore.pruneTrainingsForWorkouts(workouts);
      }
      if (onWorkouts) {
        UiState.setReady(false);
        if (!saved) {
          UiState.setStale(L10n.t(Rez.Strings.StatusCacheSaveFailed));
        }
        ItemListFactory.refreshWorkoutsList();
        WatchUi.requestUpdate();
      }
      return;
    }

    var cached = CacheStore.getPanel();
    if (cached != null && cached.size() > 0) {
      AppState.workouts = AppState.workoutsWithCleanLabels(cached);
      if (onWorkouts) {
        UiState.setStale(bannerFor(kind, code, msg));
        ItemListFactory.refreshWorkoutsList();
        WatchUi.requestUpdate();
      }
      return;
    }
    if (onWorkouts) {
      UiState.setError(errorFor(kind, code, msg));
      WatchUi.requestUpdate();
    }
  }

  function fetchTrainings() as Void {
    if (AppState.selectedWorkout == null) {
      return;
    }
    TurnosApi.fetchTrainings(AppState.selectedWorkout, method(:afterTrainings));
  }

  function afterTrainings(args as Lang.Array) as Void {
    var ok = args[0] as Boolean;
    var code = args[2] as Number;
    var kind = args[3] as String;
    var msg = args[4] as String;
    var wid = AppState.selectedWorkout != null
      ? AppState.workoutId(AppState.selectedWorkout)
      : "";
    var list = null;
    if (ok && args[1] instanceof Lang.Array) {
      list = args[1] as Lang.Array;
    }
    var onTrainings = AppController.currentScreen == AppController.SCREEN_TRAININGS;
    var isV2 = AppController.isV2Workout();
    if (list != null) {
      var saved = CacheStore.saveTrainings(wid, list);
      if (saved && list.size() > 0) {
        CacheStore.prunePlaniForTrainings(list);
      }
      AppState.trainings = list;
      if (onTrainings) {
        UiState.setReady(false);
        if (!saved) {
          UiState.setStale(L10n.t(Rez.Strings.StatusCacheSaveFailed));
        }
        if (isV2) {
          if (AppState.selectedWeek >= 0) {
            ItemListFactory.refreshWeekSessions(AppState.selectedWeek);
          } else {
            ItemListFactory.replaceTrainingsLoadingWithWeeksMenu();
          }
        } else {
          ItemListFactory.replaceTrainingsLoading();
        }
        WatchUi.requestUpdate();
      }
      return;
    }

    var cached = wid.length() > 0 ? CacheStore.getTrainings(wid) : null;
    if (cached != null && cached.size() > 0) {
      AppState.trainings = cached;
      if (onTrainings) {
        UiState.setStale(bannerFor(kind, code, msg));
        if (isV2) {
          if (AppState.selectedWeek >= 0) {
            ItemListFactory.refreshWeekSessions(AppState.selectedWeek);
          } else {
            ItemListFactory.refreshWeeksMenu();
          }
        } else {
          ItemListFactory.refreshTrainingsList();
        }
        WatchUi.requestUpdate();
      }
      return;
    }
    if (onTrainings) {
      UiState.setError(errorFor(kind, code, msg));
      if (isV2 && AppState.selectedWeek < 0 && ItemListFactory.hasWeeksMenu()) {
        ItemListFactory.refreshWeeksMenu();
      }
      WatchUi.requestUpdate();
    }
  }

  function fetchDetail() as Void {
    if (AppState.selectedTraining == null) {
      return;
    }
    TurnosApi.fetchDetail(AppState.selectedTraining, method(:afterDetail));
  }

  function afterDetail(args as Lang.Array) as Void {
    var ok = args[0] as Boolean;
    var code = args[2] as Number;
    var kind = args[3] as String;
    var msg = args[4] as String;
    var tid = AppState.selectedTraining != null
      ? AppState.trainingId(AppState.selectedTraining)
      : "";
    var detail = null;
    if (ok && args[1] instanceof Lang.Dictionary) {
      detail = args[1] as Lang.Dictionary;
    }
    if (detail != null) {
      var saved = CacheStore.savePlani(tid, detail);
      if (AppController.currentScreen == AppController.SCREEN_DETAIL) {
        applyDetail(detail);
        UiState.setReady(false);
        if (!saved) {
          UiState.setStale(L10n.t(Rez.Strings.StatusCacheSaveFailed));
        }
        WatchUi.requestUpdate();
      }
      return;
    }

    if (AppController.currentScreen != AppController.SCREEN_DETAIL) {
      return;
    }
    var cached = tid.length() > 0 ? CacheStore.getPlani(tid) : null;
    if (cached != null) {
      if (AppState.detailBody.length() == 0) {
        applyDetail(cached);
      }
      UiState.setStale(bannerFor(kind, code, msg));
      WatchUi.requestUpdate();
      return;
    }
    UiState.setError(errorFor(kind, code, msg));
    WatchUi.requestUpdate();
  }

  function markDone() as Void {
    if (_markingDone || !AppController.canMarkDone()) {
      return;
    }
    _markingDone = true;
    UiState.setNotice(L10n.t(Rez.Strings.MarkDoneSaving), Graphics.COLOR_LT_GRAY, 0);
    WatchUi.requestUpdate();
    TurnosApi.markDone(AppState.selectedTraining, method(:afterMarkDone));
  }

  function afterMarkDone(args as Lang.Array) as Void {
    _markingDone = false;
    if (args[0] as Boolean) {
      UiState.setNotice(L10n.t(Rez.Strings.MarkDoneOk), Graphics.COLOR_GREEN, NOTICE_MS);
      WatchUi.requestUpdate();
      return;
    }
    var msg = L10n.t(Rez.Strings.MarkDoneFailed);
    if (HttpSupport.isOffline(args[2] as Number)) {
      msg = L10n.t(Rez.Strings.MarkDoneOffline);
    } else if ((args[3] as String).equals(HttpSupport.KIND_AUTH)) {
      msg = L10n.t(Rez.Strings.MarkDoneAuth);
    }
    if (AppController.currentScreen == AppController.SCREEN_DETAIL) {
      UiState.setNotice(msg, Graphics.COLOR_RED, NOTICE_MS);
    } else {
      // The user already left the training: do not lose the failure.
      UiState.clearNotice();
      UiState.banner = msg;
      UiState.bannerWarning = true;
    }
    WatchUi.requestUpdate();
  }

  function applyDetail(item as Lang.Dictionary) as Void {
    var title = AppState.dictString(item, "titulo");
    var body = AppState.dictString(item, "detalle");
    if (body.length() == 0) {
      body = L10n.t(Rez.Strings.ErrorNoDetail);
    }
    var changed = !AppState.detailTitle.equals(title) ||
      !AppState.detailBody.equals(body);
    AppState.detailTitle = title;
    AppState.detailBody = body;
    if (changed) {
      AppState.detailLines = [] as Lang.Array;
      AppState.scrollOffset = 0;
    }
  }
}
