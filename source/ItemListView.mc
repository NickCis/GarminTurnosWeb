import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Timer;
import Toybox.WatchUi;

module ListUi {
  const STYLE_WORKOUTS = 0;
  const STYLE_TRAININGS = 1;
  const TICK_MS = 50;
  const KIND_HEADER = "header";
  const KIND_ITEM = "item";
  const TEXT_LEFT = 42;

  function headerEntry(text as String) as Lang.Dictionary {
    return {
      "kind" => KIND_HEADER,
      "text" => text,
      "subtitle" => "",
      "tidx" => -1
    };
  }

  function itemEntry(text as String, subtitle as String, tidx as Number) as Lang.Dictionary {
    return {
      "kind" => KIND_ITEM,
      "text" => text,
      "subtitle" => subtitle,
      "tidx" => tidx
    };
  }

  function isHeader(entry as Lang.Dictionary) as Boolean {
    var k = entry.get("kind");
    return k != null && k instanceof String && (k as String).equals(KIND_HEADER);
  }
}

class ItemListView extends WatchUi.View {

  var _title as String;
  var _entries as Lang.Array;
  var _emptyMsg as String;
  var _style as Number;
  var _centerIndex as Number = 0;
  var _pendingCenter as Number or Null = null;
  var _rowHeight as Number = 80;
  var _anim as SlotScrollAnimator or Null = null;
  var _listTimer as Timer.Timer or Null = null;
  var _visible as Boolean = false;
  var _marquee as TextMarquee;
  var _marqueeTextW as Number = 0;
  var _marqueeClipW as Number = 0;

  function initialize(title as String, entries as Lang.Array, emptyMsg as String, style as Number) {
    View.initialize();
    _title = title;
    _entries = entries;
    _emptyMsg = emptyMsg;
    _style = style;
    _anim = new SlotScrollAnimator();
    _marquee = new TextMarquee();
    _centerIndex = minCenterIndex();
  }

  function minCenterIndex() as Number {
    for (var i = 0; i < _entries.size(); i++) {
      if (!isHeaderIndex(i)) {
        return i;
      }
    }
    return 0;
  }

  function maxCenterIndex() as Number {
    for (var i = _entries.size() - 1; i >= 0; i--) {
      if (!isHeaderIndex(i)) {
        return i;
      }
    }
    return 0;
  }

  function isHeaderIndex(idx as Number) as Boolean {
    if (idx < 0 || idx >= _entries.size()) {
      return false;
    }
    var e = _entries[idx];
    if (e instanceof Lang.Dictionary) {
      return ListUi.isHeader(e as Lang.Dictionary);
    }
    return false;
  }

  function hasSelectableEntries() as Boolean {
    for (var i = 0; i < _entries.size(); i++) {
      if (!isHeaderIndex(i)) {
        return true;
      }
    }
    return false;
  }

  function nextSelectableIndex(start as Number, delta as Number) as Number or Null {
    if (delta == 0) {
      return null;
    }
    var idx = start + delta;
    while (idx >= 0 && idx < _entries.size()) {
      if (!isHeaderIndex(idx)) {
        return idx;
      }
      idx += delta;
    }
    return null;
  }

  function focusTidx(tidx as Number) as Void {
    for (var i = 0; i < _entries.size(); i++) {
      if (isHeaderIndex(i)) {
        continue;
      }
      var e = _entries[i];
      if (e instanceof Lang.Dictionary) {
        var t = (e as Lang.Dictionary).get("tidx");
        if (t instanceof Lang.Number && (t as Lang.Number) == tidx) {
          _centerIndex = i;
          _pendingCenter = null;
          if (_anim != null) {
            _anim.reset();
          }
          _marquee.reset();
          break;
        }
      }
    }
    WatchUi.requestUpdate();
  }

  function setEntries(entries as Lang.Array) as Void {
    var keepTidx = -1;
    var current = entryAtIndex(_centerIndex);
    if (current != null) {
      var t = current.get("tidx");
      if (t instanceof Lang.Number) {
        keepTidx = t as Lang.Number;
      }
    }
    _entries = entries;
    _pendingCenter = null;
    if (_anim != null) {
      _anim.reset();
    }
    _marquee.reset();
    _centerIndex = minCenterIndex();
    if (keepTidx >= 0) {
      for (var i = 0; i < _entries.size(); i++) {
        if (isHeaderIndex(i)) {
          continue;
        }
        var e = _entries[i];
        if (e instanceof Lang.Dictionary) {
          var t = (e as Lang.Dictionary).get("tidx");
          if (t instanceof Lang.Number && (t as Lang.Number) == keepTidx) {
            _centerIndex = i;
            break;
          }
        }
      }
    }
    WatchUi.requestUpdate();
  }

  function getIndex() as Number {
    return _centerIndex;
  }

  function onShow() as Void {
    _visible = true;
  }

  function onHide() as Void {
    _visible = false;
    stopListTimer();
  }

  // Battery: the timer only runs while something moves (row slide or marquee).
  function needsListTimer() as Boolean {
    return _pendingCenter != null || _marqueeTextW > _marqueeClipW;
  }

  function startListTimer() as Void {
    if (!_visible || _listTimer != null) {
      return;
    }
    var t = new Timer.Timer();
    _listTimer = t;
    t.start(method(:tickListFrame), ListUi.TICK_MS, true);
  }

  function stopListTimer() as Void {
    if (_listTimer != null) {
      _listTimer.stop();
      _listTimer = null;
    }
  }

  function getSelectedEntry() as Lang.Dictionary or Null {
    return entryAtIndex(_centerIndex);
  }

  function canMove(delta as Number) as Boolean {
    return nextSelectableIndex(_centerIndex, delta) != null;
  }

  function moveSelection(delta as Number) as Void {
    moveSlotSelection(delta);
  }

  function moveSlotSelection(delta as Number) as Void {
    if (_entries.size() == 0 || !canMove(delta)) {
      return;
    }
    if (_anim != null && _anim.isAnimating()) {
      return;
    }
    var next = nextSelectableIndex(_centerIndex, delta);
    if (next == null) {
      return;
    }
    _pendingCenter = next as Number;
    _marquee.reset();
    if (_anim != null) {
      _anim.startSlide(_rowHeight, -(_pendingCenter - _centerIndex));
      startListTimer();
    } else {
      _centerIndex = _pendingCenter;
      _pendingCenter = null;
    }
    WatchUi.requestUpdate();
  }

  function tickListFrame() as Void {
    if (_anim == null) {
      return;
    }
    var changed = _anim.tick();
    var before = _marquee.getOffset();
    _marquee.tick(_marqueeTextW, _marqueeClipW);
    if (_marquee.getOffset() != before) {
      changed = true;
    }
    if (changed) {
      WatchUi.requestUpdate();
    }
    if (!_anim.isAnimating() && _pendingCenter != null) {
      _centerIndex = _pendingCenter;
      _pendingCenter = null;
      _anim.reset();
      _marquee.reset();
      WatchUi.requestUpdate();
    }
    if (!needsListTimer()) {
      stopListTimer();
    }
  }

  function entryAtIndex(idx as Number) as Lang.Dictionary or Null {
    if (idx < 0 || idx >= _entries.size()) {
      return null;
    }
    var e = _entries[idx];
    if (e instanceof Lang.Dictionary) {
      return e as Lang.Dictionary;
    }
    return null;
  }

  function entryText(entry as Lang.Dictionary) as String {
    var t = entry.get("text");
    if (t instanceof String) {
      return t as String;
    }
    return t != null ? t.toString() : "";
  }

  function entrySubtitle(entry as Lang.Dictionary) as String {
    var sub = entry.get("subtitle");
    if (sub instanceof String) {
      return sub as String;
    }
    return "";
  }

  function onUpdate(dc as Graphics.Dc) as Void {
    dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_BLACK);
    dc.clear();

    RoundUi.drawMenuHint(dc);

    if (_entries.size() == 0 || !hasSelectableEntries()) {
      var msg = _emptyMsg;
      var color = Graphics.COLOR_LT_GRAY;
      if (UiState.error != null) {
        msg = UiState.error;
        color = Graphics.COLOR_RED;
      }
      RoundUi.drawCenteredLine(
        dc,
        RoundUi.centerY(dc),
        msg,
        Graphics.FONT_SMALL,
        color
      );
      RoundUi.drawStatusBanner(dc, UiState.banner, UiState.bannerWarning);
      return;
    }

    drawSlots(dc);
    RoundUi.drawStatusBanner(dc, UiState.banner, UiState.bannerWarning);
  }

  function drawSlots(dc as Graphics.Dc) as Void {
    _rowHeight = SlotListRender.rowHeight(dc);
    var center = entryAtIndex(_centerIndex);
    if (center != null && !ListUi.isHeader(center)) {
      _marqueeTextW = dc.getTextWidthInPixels(entryText(center), Graphics.FONT_SMALL);
      _marqueeClipW = dc.getWidth() - SlotListRender.TEXT_LEFT - 16;
    } else {
      _marqueeTextW = 0;
      _marqueeClipW = 0;
    }
    if (needsListTimer()) {
      startListTimer();
    }
    var offsetY = _anim != null ? _anim.getOffsetY() : 0;
    SlotListRender.drawSlots(
      dc,
      _entries,
      _centerIndex,
      offsetY,
      _marquee.getOffset()
    );
  }
}

class ItemListDelegate extends WatchUi.BehaviorDelegate {

  var _view as ItemListView;
  var _onSelect as Method;

  function initialize(view as ItemListView, onSelect as Method) {
    BehaviorDelegate.initialize();
    _view = view;
    _onSelect = onSelect;
  }

  function onMenu() as Boolean {
    MenuInput.undoSpuriousUpScroll(method(:undoUpScroll));
    return MenuInput.handleMenuBehavior();
  }

  function undoUpScroll(_ as Lang.Object or Null) as Void {
    _view.moveSelection(1);
  }

  function onKey(evt as WatchUi.KeyEvent) as Boolean {
    if (MenuInput.handleKey(evt)) {
      return true;
    }
    var key = evt.getKey();
    if (key == WatchUi.KEY_DOWN) {
      _view.moveSelection(1);
      return true;
    }
    if (key == WatchUi.KEY_UP) {
      MenuInput.markUpPress();
      _view.moveSelection(-1);
      return true;
    }
    return false;
  }

  function onUp() as Boolean {
    MenuInput.markUpPress();
    _view.moveSelection(-1);
    return true;
  }

  function onDown() as Boolean {
    _view.moveSelection(1);
    return true;
  }

  function onPreviousPage() as Boolean {
    MenuInput.markUpPress();
    _view.moveSelection(-1);
    return true;
  }

  function onNextPage() as Boolean {
    _view.moveSelection(1);
    return true;
  }

  function onSelect() as Boolean {
    invokeSelect();
    return true;
  }

  function onStart() as Boolean {
    invokeSelect();
    return true;
  }

  function invokeSelect() as Void {
    _onSelect.invoke([_view] as Lang.Array);
  }
}

class WorkoutsItemListDelegate extends ItemListDelegate {

  function initialize(view as ItemListView) {
    ItemListDelegate.initialize(view, method(:onWorkoutSelected));
    AppController.setScreen(AppController.SCREEN_WORKOUTS);
  }

  function onWorkoutSelected(args as Lang.Array) as Void {
    var view = args[0] as ItemListView;
    var entry = view.getSelectedEntry();
    if (entry == null || ListUi.isHeader(entry)) {
      return;
    }
    var tidx = entry.get("tidx");
    if (tidx == null || !(tidx instanceof Number)) {
      return;
    }
    var idx = tidx as Number;
    if (idx < 0 || idx >= AppState.workouts.size()) {
      return;
    }
    var sel = AppState.workouts[idx];
    if (!(sel instanceof Lang.Dictionary)) {
      return;
    }
    AppState.selectedWorkout = sel as Lang.Dictionary;
    AppState.selectedTraining = null;
    AppController.flows().openTrainings(false);
  }

  function onBack() as Boolean {
    if (UiState.error != null || AppState.workouts.size() == 0) {
      UiState.resetError();
      UiState.clearBanner();
      ItemListFactory.reset();
      ConfigureFlow.showIntro(WatchUi.SLIDE_RIGHT);
      return true;
    }
    return false;
  }
}

class TrainingsItemListDelegate extends ItemListDelegate {

  function initialize(view as ItemListView) {
    ItemListDelegate.initialize(view, method(:onTrainingSelected));
    AppController.setScreen(AppController.SCREEN_TRAININGS);
  }

  function onTrainingSelected(args as Lang.Array) as Void {
    var view = args[0] as ItemListView;
    var entry = view.getSelectedEntry();
    if (entry == null || ListUi.isHeader(entry)) {
      return;
    }
    var tidx = entry.get("tidx");
    if (tidx == null || !(tidx instanceof Number)) {
      return;
    }
    var idx = tidx as Number;
    if (idx < 0 || idx >= AppState.trainings.size()) {
      return;
    }
    var sel = AppState.trainings[idx];
    if (!(sel instanceof Lang.Dictionary)) {
      return;
    }
    AppState.selectedTraining = sel as Lang.Dictionary;
    AppController.flows().openDetail(false);
  }

  function onBack() as Boolean {
    return NavHelper.handleBackFromList(NavHelper.LIST_TRAININGS);
  }
}

class TrainingsWeekItemListDelegate extends TrainingsItemListDelegate {
  function initialize(view as ItemListView) {
    TrainingsItemListDelegate.initialize(view);
  }

  function onBack() as Boolean {
    return NavHelper.handleBackFromList(NavHelper.LIST_WEEK_SESSIONS);
  }
}

class WeeksItemListDelegate extends ItemListDelegate {
  function initialize(view as ItemListView) {
    ItemListDelegate.initialize(view, method(:onWeekSelected));
    AppController.setScreen(AppController.SCREEN_TRAININGS);
  }

  function onWeekSelected(args as Lang.Array) as Void {
    var view = args[0] as ItemListView;
    var entry = view.getSelectedEntry();
    if (entry == null || ListUi.isHeader(entry)) {
      return;
    }
    var week = entry.get("tidx");
    if (week instanceof Lang.Number) {
      AppController.flows().openWeek(week as Lang.Number);
    }
  }

  function onBack() as Boolean {
    return NavHelper.handleBackFromList(NavHelper.LIST_TRAININGS);
  }
}

module ItemListFactory {
  var _workoutsView as ItemListView or Null = null;
  var _trainingsView as ItemListView or Null = null;
  var _weeksView as ItemListView or Null = null;

  function workoutEntries() as Lang.Array {
    var entries = [] as Lang.Array;
    entries.add(ListUi.headerEntry(L10n.t(Rez.Strings.WorkoutsTitle)));
    for (var i = 0; i < AppState.workouts.size(); i++) {
      var item = AppState.workouts[i];
      if (item instanceof Lang.Dictionary) {
        entries.add(
          ListUi.itemEntry(AppState.workoutLabel(item as Lang.Dictionary), "", i)
        );
      }
    }
    return entries;
  }

  function trainingEntries() as Lang.Array {
    var entries = [] as Lang.Array;
    entries.add(ListUi.headerEntry(L10n.t(Rez.Strings.TrainingsTitle)));
    var lastWeek = -2;
    for (var i = 0; i < AppState.trainings.size(); i++) {
      var item = AppState.trainings[i];
      if (!(item instanceof Lang.Dictionary)) {
        continue;
      }
      var d = item as Lang.Dictionary;
      var week = AppState.trainingWeek(d);
      if (week >= 0 && week != lastWeek) {
        entries.add(ListUi.headerEntry(
          L10n.tf(Rez.Strings.WeekHeaderFormat, [week.toString()] as Lang.Array)
        ));
        lastWeek = week;
      }
      entries.add(
        ListUi.itemEntry(
          AppState.dictString(d, "titulo"),
          AppState.trainingSubtitle(d),
          i
        )
      );
    }
    return entries;
  }

  function weekTrainingEntries(week as Number) as Lang.Array {
    var entries = [] as Lang.Array;
    entries.add(ListUi.headerEntry(
      L10n.tf(Rez.Strings.WeekHeaderFormat, [week.toString()] as Lang.Array)
    ));
    for (var i = 0; i < AppState.trainings.size(); i++) {
      var item = AppState.trainings[i];
      if (!(item instanceof Lang.Dictionary)) {
        continue;
      }
      var d = item as Lang.Dictionary;
      if (AppState.trainingWeek(d) != week) {
        continue;
      }
      var day = AppState.trainingSubtitle(d);
      var name = AppState.dictString(d, "titulo");
      if (name.length() == 0) {
        name = day;
      }
      if (name.length() == 0) {
        name = L10n.t(Rez.Strings.TrainingsTitle);
      }
      // Primary: training name. Secondary: day. Use two title lines.
      var entry = ListUi.itemEntry(name, day, i);
      entry.put("bottomSubtitle", true);
      entries.add(entry);
    }
    return entries;
  }

  function openWorkoutsList() as Void {
    var view = new ItemListView(
      L10n.t(Rez.Strings.WorkoutsTitle),
      workoutEntries(),
      L10n.t(Rez.Strings.EmptyWorkouts),
      ListUi.STYLE_WORKOUTS
    );
    _workoutsView = view;
    WatchUi.switchToView(view, new WorkoutsItemListDelegate(view), WatchUi.SLIDE_LEFT);
  }

  function refreshWorkoutsList() as Void {
    if (_workoutsView != null) {
      _workoutsView.setEntries(workoutEntries());
    } else {
      openWorkoutsList();
    }
  }

  function weekMenuEntries() as Lang.Array {
    var entries = [] as Lang.Array;
    entries.add(ListUi.headerEntry(L10n.t(Rez.Strings.WeeksTitle)));
    var current = AppState.currentWeek();
    var weeks = AppState.trainingWeeks();
    for (var i = 0; i < weeks.size(); i++) {
      var week = weeks[i];
      if (!(week instanceof Lang.Number)) {
        continue;
      }
      var n = week as Lang.Number;
      var subtitle = L10n.tf(
        Rez.Strings.WeekSessionCountFormat,
        [AppState.weekSessionCount(n).toString()] as Lang.Array
      );
      if (n == current) {
        subtitle = L10n.t(Rez.Strings.WeekCurrentLabel) + " - " + subtitle;
      }
      entries.add(ListUi.itemEntry(
        L10n.tf(Rez.Strings.WeekHeaderFormat, [n.toString()] as Lang.Array),
        subtitle,
        n
      ));
    }
    return entries;
  }

  function focusCurrentWeek(view as ItemListView) as Void {
    var current = AppState.currentWeek();
    if (current >= 0) {
      view.focusTidx(current);
    }
  }

  function pushWeeksMenu() as Void {
    var view = new ItemListView(
      L10n.t(Rez.Strings.WeeksTitle),
      weekMenuEntries(),
      L10n.t(Rez.Strings.EmptyWeeks),
      ListUi.STYLE_TRAININGS
    );
    _weeksView = view;
    focusCurrentWeek(view);
    WatchUi.pushView(view, new WeeksItemListDelegate(view), WatchUi.SLIDE_LEFT);
  }

  function refreshWeeksMenu() as Void {
    if (_weeksView != null) {
      _weeksView.setEntries(weekMenuEntries());
      focusCurrentWeek(_weeksView);
    } else {
      pushWeeksMenu();
    }
  }

  function hasWeeksMenu() as Boolean {
    return _weeksView != null;
  }

  function replaceTrainingsLoadingWithWeeksMenu() as Void {
    if (_weeksView != null) {
      _weeksView.setEntries(weekMenuEntries());
      focusCurrentWeek(_weeksView);
      return;
    }
    try {
      WatchUi.popView(WatchUi.SLIDE_IMMEDIATE);
    } catch (ex) {
    }
    pushWeeksMenu();
  }

  function clearWeeksView() as Void {
    _weeksView = null;
  }

  function pushWeekSessions(week as Number) as Void {
    var view = new ItemListView(
      L10n.tf(Rez.Strings.WeekHeaderFormat, [week.toString()] as Lang.Array),
      weekTrainingEntries(week),
      L10n.t(Rez.Strings.EmptyTrainings),
      ListUi.STYLE_TRAININGS
    );
    _trainingsView = view;
    WatchUi.pushView(view, new TrainingsWeekItemListDelegate(view), WatchUi.SLIDE_LEFT);
  }

  function refreshWeekSessions(week as Number) as Void {
    if (_trainingsView != null) {
      _trainingsView.setEntries(weekTrainingEntries(week));
    } else {
      pushWeekSessions(week);
    }
  }

  function pushTrainingsList() as Void {
    var view = new ItemListView(
      L10n.t(Rez.Strings.TrainingsTitle),
      trainingEntries(),
      L10n.t(Rez.Strings.EmptyTrainings),
      ListUi.STYLE_TRAININGS
    );
    _trainingsView = view;
    WatchUi.pushView(view, new TrainingsItemListDelegate(view), WatchUi.SLIDE_LEFT);
  }

  function refreshTrainingsList() as Void {
    if (_trainingsView != null) {
      _trainingsView.setEntries(trainingEntries());
    } else {
      pushTrainingsList();
    }
  }

  function pushTrainingsLoading() as Void {
    WatchUi.pushView(new TrainingsView(), new TrainingsDelegate(), WatchUi.SLIDE_LEFT);
  }

  function hasTrainingsList() as Boolean {
    return _trainingsView != null;
  }

  function replaceTrainingsLoading() as Void {
    if (_trainingsView != null) {
      _trainingsView.setEntries(trainingEntries());
      return;
    }
    try {
      WatchUi.popView(WatchUi.SLIDE_IMMEDIATE);
    } catch (ex) {
    }
    pushTrainingsList();
  }

  function focusWorkout(tidx as Number) as Void {
    if (_workoutsView != null) {
      _workoutsView.focusTidx(tidx);
    }
  }

  function focusWeek(week as Number) as Void {
    if (_weeksView != null) {
      _weeksView.focusTidx(week);
    }
  }

  function focusTraining(tidx as Number) as Void {
    if (_trainingsView != null) {
      _trainingsView.focusTidx(tidx);
    }
  }

  function clearTrainingsView() as Void {
    _trainingsView = null;
  }

  function reset() as Void {
    _workoutsView = null;
    _trainingsView = null;
    _weeksView = null;
  }
}
