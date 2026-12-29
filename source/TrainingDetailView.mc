import Toybox.Graphics;
import Toybox.Lang;
import Toybox.System;
import Toybox.Timer;
import Toybox.WatchUi;

class TrainingDetailView extends WatchUi.View {
  const MARQUEE_TICK_MS = 50;
  const CLOCK_TICK_MS = 1000;

  var _linesKey as String = "";
  var _bodyTop as Number = 68;
  var _lineH as Number = 14;
  var _maxScrollOffset as Number = 0;
  var _loadingAnimation as LoadingAnimationController;
  var _marquee as TextMarquee;
  var _titleW as Number = 0;
  var _titleClipW as Number = 0;
  var _headerLine as String = "";
  var _timer as Timer.Timer or Null = null;
  var _timerMs as Number = 0;

  function initialize() {
    View.initialize();
    _loadingAnimation = new LoadingAnimationController();
    _marquee = new TextMarquee();
    _marquee.reset();
  }

  function onShow() as Void {
    startTimer(CLOCK_TICK_MS);
  }

  function onHide() as Void {
    _loadingAnimation.stop(self);
    stopTimer();
  }

  // The fast tick is only needed while the title scrolls; otherwise one tick
  // per second is enough to keep the clock and the notice up to date.
  function startTimer(ms as Number) as Void {
    if (_timer != null && _timerMs == ms) {
      return;
    }
    stopTimer();
    var t = new Timer.Timer();
    _timer = t;
    _timerMs = ms;
    t.start(method(:onTick), ms, true);
  }

  function stopTimer() as Void {
    if (_timer != null) {
      _timer.stop();
      _timer = null;
    }
  }

  function onTick() as Void {
    if (UiState.loading || UiState.error != null) {
      return;
    }
    var before = _marquee.getOffset();
    _marquee.tick(_titleW, _titleClipW);
    if (_marquee.getOffset() != before || !headerLine().equals(_headerLine)) {
      WatchUi.requestUpdate();
    }
    startTimer(_titleW > _titleClipW ? MARQUEE_TICK_MS : CLOCK_TICK_MS);
  }

  // Line below the title: the time of day, or a temporary notice.
  function headerLine() as String {
    var notice = UiState.currentNotice();
    if (notice != null) {
      return notice;
    }
    var now = System.getClockTime();
    var hour = now.hour;
    if (!System.getDeviceSettings().is24Hour) {
      hour = hour % 12;
      if (hour == 0) {
        hour = 12;
      }
    }
    return hour.toString() + ":" + now.min.format("%02d");
  }

  function onUpdate(dc as Graphics.Dc) as Void {
    dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_BLACK);
    dc.clear();

    RoundUi.drawMenuHint(dc);

    if (UiState.loading) {
      var lv = new LoadingView();
      lv.onUpdate(dc);
      _loadingAnimation.ensure(self, dc);
      return;
    }

    _loadingAnimation.stop(self);

    if (UiState.error != null) {
      RoundUi.drawCenteredLine(
        dc,
        RoundUi.centerY(dc),
        UiState.error,
        Graphics.FONT_SMALL,
        Graphics.COLOR_RED
      );
      RoundUi.drawStatusBanner(dc, UiState.banner, UiState.bannerWarning);
      return;
    }

    _bodyTop = drawTitleBlock(dc);
    var lines = getDisplayLines(dc, _bodyTop);
    _lineH = DetailTextLayout.lineHeight(dc);
    _maxScrollOffset = DetailTextLayout.maxScrollOffset(dc, lines.size(), _bodyTop, _lineH);

    if (AppState.scrollOffset > _maxScrollOffset) {
      AppState.scrollOffset = _maxScrollOffset;
    }

    var start = AppState.scrollOffset;
    var bodyBottom = dc.getHeight();
    var idx = start;

    while (idx < lines.size()) {
      var lineY = _bodyTop + (idx - start) * _lineH;
      if (lineY >= bodyBottom) {
        break;
      }
      var line = lines[idx];
      if (line instanceof String) {
        drawBodyLine(dc, line as String, lineY);
      }
      idx += 1;
    }
    RoundUi.drawStatusBanner(dc, UiState.banner, UiState.bannerWarning);
  }

  function drawBodyLine(dc as Graphics.Dc, text as String, y as Number) as Void {
    var textX = DetailTextLayout.textXAt(dc, y);
    var maxW = DetailTextLayout.maxWidthAt(dc, y);
    RoundUi.drawClippedText(
      dc,
      textX,
      y + _lineH / 2,
      maxW,
      _lineH,
      text,
      DetailUi.BODY_FONT,
      Graphics.COLOR_WHITE,
      0
    );
  }

  function drawTitleBlock(dc as Graphics.Dc) as Number {
    var y = DetailUi.TITLE_TOP;
    var title = AppState.detailTitle;
    _titleClipW = DetailTextLayout.titleWidth(dc);
    _titleW = dc.getTextWidthInPixels(title, DetailUi.TITLE_FONT);
    if (title.length() > 0) {
      dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
      RoundUi.drawMarqueeLine(
        dc,
        (dc.getWidth() - _titleClipW) / 2,
        y,
        _titleClipW,
        title,
        DetailUi.TITLE_FONT,
        true,
        _marquee.getOffset()
      );
      y += DetailTextLayout.titleLineHeight(dc);
    }
    _headerLine = headerLine();
    var color = UiState.currentNotice() != null ? UiState.noticeColor : Graphics.COLOR_LT_GRAY;
    dc.setColor(color, Graphics.COLOR_TRANSPARENT);
    dc.drawText(
      RoundUi.centerX(dc),
      y,
      Graphics.FONT_XTINY,
      RoundUi.ellipsizeLine(
        dc, _headerLine, Graphics.FONT_XTINY, DetailTextLayout.maxWidthAt(dc, y)
      ),
      Graphics.TEXT_JUSTIFY_CENTER
    );
    y += dc.getFontHeight(Graphics.FONT_XTINY) + 2;
    return y + DetailUi.TITLE_BODY_GAP;
  }

  function getDisplayLines(dc as Graphics.Dc, bodyTop as Number) as Lang.Array {
    var key = AppState.detailTitle + "\n" + AppState.detailBody + "\n" + bodyTop.toString();
    if (key.equals(_linesKey) && AppState.detailLines.size() > 0) {
      return AppState.detailLines;
    }
    _linesKey = key;
    AppState.detailLines = DetailTextLayout.breakIntoVisualLines(dc, AppState.detailBody, bodyTop);
    return AppState.detailLines;
  }

  function scrollLine(delta as Number) as Void {
    var lines = AppState.detailLines;
    if (lines.size() == 0) {
      return;
    }
    var next = AppState.scrollOffset + delta;
    if (next < 0) {
      next = 0;
    }
    if (next > _maxScrollOffset) {
      next = _maxScrollOffset;
    }
    if (next != AppState.scrollOffset) {
      AppState.scrollOffset = next;
      WatchUi.requestUpdate();
    }
  }
}

class TrainingDetailDelegate extends WatchUi.BehaviorDelegate {

  var _view as TrainingDetailView;

  function initialize(view as TrainingDetailView) {
    BehaviorDelegate.initialize();
    _view = view;
    AppController.setScreen(AppController.SCREEN_DETAIL);
  }

  function onMenu() as Boolean {
    return MenuInput.handleMenuBehavior();
  }

  function onKey(evt as WatchUi.KeyEvent) as Boolean {
    if (MenuInput.handleKey(evt)) {
      return true;
    }
    var key = evt.getKey();
    if (key == WatchUi.KEY_DOWN) {
      _view.scrollLine(1);
      return true;
    }
    if (key == WatchUi.KEY_UP) {
      _view.scrollLine(-1);
      return true;
    }
    return false;
  }

  // Start: actions for this training. Only the new API can store results.
  function onSelect() as Boolean {
    if (!AppController.canMarkDone()) {
      return false;
    }
    WatchUi.pushView(new TrainingMenu(), new TrainingMenuDelegate(), WatchUi.SLIDE_UP);
    return true;
  }

  function onBack() as Boolean {
    return NavHelper.handleBackFromDetail();
  }

  function onUp() as Boolean {
    _view.scrollLine(-1);
    return true;
  }

  function onDown() as Boolean {
    _view.scrollLine(1);
    return true;
  }

  function onPreviousPage() as Boolean {
    _view.scrollLine(-1);
    return true;
  }

  function onNextPage() as Boolean {
    _view.scrollLine(1);
    return true;
  }
}
