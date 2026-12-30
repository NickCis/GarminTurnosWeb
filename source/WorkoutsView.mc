import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Timer;
import Toybox.WatchUi;

class WorkoutsView extends WatchUi.View {
  var _loadingAnimation as LoadingAnimationController;
  var _openTimer as Timer.Timer or Null = null;

  function initialize() {
    View.initialize();
    _loadingAnimation = new LoadingAnimationController();
  }

  function onShow() as Void {
    maybeOpenList();
    WatchUi.requestUpdate();
  }

  function onHide() as Void {
    _loadingAnimation.stop(self);
    stopOpenTimer();
  }

  function maybeOpenList() as Void {
    if (UiState.starting || UiState.loading || UiState.error != null || AppState.workouts.size() == 0) {
      return;
    }
    if (_openTimer != null) {
      return;
    }
    _openTimer = new Timer.Timer();
    _openTimer.start(method(:openListNow), 80, false);
  }

  function openListNow() as Void {
    _openTimer = null;
    if (AppController.currentScreen != AppController.SCREEN_WORKOUTS) {
      return;
    }
    // onHide() cancels the timer, so this view is still the current one.
    ItemListFactory.openWorkoutsList();
  }

  function stopOpenTimer() as Void {
    if (_openTimer != null) {
      _openTimer.stop();
      _openTimer = null;
    }
  }

  function onUpdate(dc as Graphics.Dc) as Void {
    maybeOpenList();
    dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_BLACK);
    dc.clear();
    var h = dc.getHeight();

    RoundUi.drawMenuHint(dc);

    if (UiState.starting) {
      return;
    }

    if (UiState.loading) {
      var lv = new LoadingView();
      lv.onUpdate(dc);
      _loadingAnimation.ensure(self, dc);
      return;
    }

    _loadingAnimation.stop(self);

    if (UiState.error != null) {
      dc.setColor(Graphics.COLOR_RED, Graphics.COLOR_TRANSPARENT);
      RoundUi.drawCenteredLine(dc, h / 2, UiState.error, Graphics.FONT_SMALL, Graphics.COLOR_RED);
      RoundUi.drawStatusBanner(dc, UiState.banner, UiState.bannerWarning);
      return;
    }

    if (AppState.workouts.size() == 0) {
      RoundUi.drawCenteredLine(
        dc,
        h / 2,
        L10n.t(Rez.Strings.EmptyWorkouts),
        Graphics.FONT_SMALL,
        Graphics.COLOR_LT_GRAY
      );
      RoundUi.drawStatusBanner(dc, UiState.banner, UiState.bannerWarning);
      return;
    }

    RoundUi.drawCenteredLine(
      dc,
      h / 2,
      L10n.t(Rez.Strings.WorkoutsTitle),
      Graphics.FONT_SMALL,
      Graphics.COLOR_LT_GRAY
    );
    RoundUi.drawStatusBanner(dc, UiState.banner, UiState.bannerWarning);
  }
}

class WorkoutsDelegate extends WatchUi.BehaviorDelegate {
  var _startTimer as Timer.Timer or Null = null;

  function initialize() {
    BehaviorDelegate.initialize();
    AppController.setScreen(AppController.SCREEN_WORKOUTS);
    // This runs inside getInitialView(): switching views or handling a failed
    // request here is unsafe, so start once the view exists.
    UiState.starting = true;
    var t = new Timer.Timer();
    _startTimer = t;
    t.start(method(:startNow), 50, false);
  }

  function startNow() as Void {
    _startTimer = null;
    UiState.starting = false;
    if (!AppController.flows().resumeTraining()) {
      AppController.flows().startWorkouts(false);
    }
  }

  function onMenu() as Boolean {
    return MenuInput.handleMenuBehavior();
  }

  function onKey(evt as WatchUi.KeyEvent) as Boolean {
    return MenuInput.handleKey(evt);
  }

  function onBack() as Boolean {
    if (UiState.error != null || AppState.workouts.size() == 0) {
      UiState.resetError();
      UiState.clearBanner();
      ConfigureFlow.showIntro(WatchUi.SLIDE_RIGHT);
      return true;
    }
    return false;
  }
}

class WorkoutsBootstrapDelegate extends WatchUi.BehaviorDelegate {

  function initialize() {
    BehaviorDelegate.initialize();
    AppController.setScreen(AppController.SCREEN_WORKOUTS);
  }

  function onMenu() as Boolean {
    return MenuInput.handleMenuBehavior();
  }

  function onKey(evt as WatchUi.KeyEvent) as Boolean {
    return MenuInput.handleKey(evt);
  }

  function onBack() as Boolean {
    if (!SessionStore.hasSession()) {
      UiState.setLoading(false);
      UiState.resetError();
      ConfigureFlow.showIntro(WatchUi.SLIDE_RIGHT);
      return true;
    }
    return false;
  }
}
