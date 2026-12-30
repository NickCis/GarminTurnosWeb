import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Timer;
import Toybox.WatchUi;

module CompanySearch {
  var _task as CompanySearchTask or Null = null;
  var _pending as String or Null = null;
  var _lastQuery as String or Null = null;

  function queueQuery(query as String) as Void {
    _pending = query;
  }

  function onConfigureShown() as Void {
    if (_pending == null) {
      return;
    }
    var query = _pending;
    _pending = null;
    start(query as String);
  }

  function openQueryPicker() as Void {
    try {
      WatchUi.pushView(
        new WatchUi.TextPicker(""),
        new CompanySearchQueryDelegate(),
        WatchUi.SLIDE_LEFT
      );
    } catch (ex) {
    }
  }

  function start(query as String) as Void {
    if (HtmlUtil.trim(query).length() == 0) {
      return;
    }
    if (_task != null) {
      _task.cancel();
    }
    _lastQuery = query;
    _task = new CompanySearchTask();
    _task.start(query);
  }

  function retry() as Void {
    if (_lastQuery == null) {
      return;
    }
    start(_lastQuery as String);
  }

  function stop() as Void {
    _pending = null;
    _lastQuery = null;
    if (_task != null) {
      _task.stop();
    }
    _task = null;
  }

  function cancel() as Void {
    stop();
    UiState.clearBanner();
    WatchUi.requestUpdate();
  }

  function taskDone() as Void {
    _task = null;
  }
}

class CompanySearchTask {
  var _active as Boolean = false;
  var _query as String = "";
  var _timer as Timer.Timer or Null = null;
  var _loadingPushed as Boolean = false;

  function start(query as String) as Void {
    _active = true;
    _query = query;
    _loadingPushed = false;
    UiState.banner = L10n.t(Rez.Strings.ConfigureSearching);
    UiState.bannerWarning = false;
    HttpDebug.log("[Search] scheduled");
    try {
      if (currentIsResultMenu()) {
        // Retry from the error/no-results menu: replace it with the loader.
        WatchUi.switchToView(
          new CompanySearchLoadingView(),
          new CompanySearchLoadingDelegate(),
          WatchUi.SLIDE_LEFT
        );
      } else {
        WatchUi.pushView(
          new CompanySearchLoadingView(),
          new CompanySearchLoadingDelegate(),
          WatchUi.SLIDE_LEFT
        );
      }
      _loadingPushed = true;
    } catch (ex) {
    }
    _timer = new Timer.Timer();
    _timer.start(method(:beginSearch), 80, false);
  }

  function currentIsResultMenu() as Boolean {
    // getCurrentView() needs API 3.4. A missing symbol is a fatal error that
    // try/catch cannot stop, so check it first.
    if (!(WatchUi has :getCurrentView)) {
      return false;
    }
    try {
      var cur = WatchUi.getCurrentView();
      if (cur instanceof Lang.Array && (cur as Lang.Array).size() > 0) {
        return (cur as Lang.Array)[0] instanceof CompanyResultMenu;
      }
    } catch (ex) {
    }
    return false;
  }

  function beginSearch() as Void {
    _timer = null;
    if (!_active) {
      return;
    }
    HttpDebug.log("[Search] request");
    DirectoryApi.search(_query, method(:afterSearch));
  }

  function afterSearch(args as Lang.Array) as Void {
    if (!_active) {
      return;
    }
    _active = false;
    UiState.clearBanner();
    WatchUi.requestUpdate();
    var ok = args[0] as Boolean;
    var data = args[1];
    HttpDebug.log("[Search] result ok=" + ok.toString() + " kind=" + (args[3] as String));
    if (!ok) {
      pushMenu(null, errorMessage(args), true);
      CompanySearch.taskDone();
      return;
    }
    var results = [] as Lang.Array;
    if (data instanceof Lang.Array) {
      results = data as Lang.Array;
    }
    if (results.size() == 0) {
      pushMenu(null, L10n.t(Rez.Strings.ConfigureSearchNoResults), true);
    } else {
      pushMenu(results, "", false);
    }
    CompanySearch.taskDone();
  }

  function errorMessage(args as Lang.Array) as String {
    var msg = args[4] as String;
    if (msg.length() > 0) {
      return msg;
    }
    var kind = args[3] as String;
    var code = args[2] as Number;
    if (kind.equals(HttpSupport.KIND_NO_PHONE)) {
      return L10n.t(Rez.Strings.ErrorNoPhone);
    }
    if (kind.equals(HttpSupport.KIND_NETWORK)) {
      return L10n.tf(Rez.Strings.ErrorNetwork, [
        HttpDebug.communicationsErrorLabel(code)
      ] as Lang.Array);
    }
    if (kind.equals(HttpSupport.KIND_SERVER)) {
      return L10n.tf(Rez.Strings.ErrorServer, [code.toString()] as Lang.Array);
    }
    if (kind.equals(HttpSupport.KIND_NOT_FOUND)) {
      return L10n.t(Rez.Strings.ErrorNotAvailable);
    }
    if (kind.equals(HttpSupport.KIND_PARSE)) {
      return L10n.t(Rez.Strings.ErrorInvalidResponse);
    }
    return L10n.t(Rez.Strings.ErrorSearchFailed);
  }

  function pushMenu(
    results as Lang.Array or Null,
    emptyMsg as String,
    retry as Boolean
  ) as Void {
    var list = results == null ? [] as Lang.Array : results;
    try {
      var menu = new CompanyResultMenu(list, emptyMsg, retry);
      if (_loadingPushed) {
        WatchUi.switchToView(menu, new CompanyResultDelegate(list), WatchUi.SLIDE_LEFT);
      } else {
        WatchUi.pushView(menu, new CompanyResultDelegate(list), WatchUi.SLIDE_LEFT);
      }
      _loadingPushed = false;
    } catch (ex) {
      UiState.setError(L10n.t(Rez.Strings.ErrorSearchFailed));
      WatchUi.requestUpdate();
    }
  }

  function stop() as Void {
    _active = false;
    _loadingPushed = false;
    if (_timer != null) {
      _timer.stop();
      _timer = null;
    }
  }

  function cancel() as Void {
    stop();
    UiState.clearBanner();
    WatchUi.requestUpdate();
  }
}

class CompanySearchQueryDelegate extends WatchUi.TextPickerDelegate {
  function initialize() {
    TextPickerDelegate.initialize();
  }

  // The native TextPicker closes itself after these callbacks.
  // Do not call WatchUi.popView() here: it would pop the view below.
  function onTextEntered(text as String, changed as Boolean) as Boolean {
    HttpDebug.log("[Search] picker entered");
    CompanySearch.queueQuery(text);
    return true;
  }

  function onCancel() as Boolean {
    HttpDebug.log("[Search] picker cancel");
    return true;
  }
}

class CompanySearchLoadingView extends WatchUi.View {
  var _loadingAnimation as LoadingAnimationController;

  function initialize() {
    View.initialize();
    _loadingAnimation = new LoadingAnimationController();
  }

  function onHide() as Void {
    _loadingAnimation.stop(self);
  }

  function onUpdate(dc as Graphics.Dc) as Void {
    dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_BLACK);
    dc.clear();
    RoundUi.drawCenteredLine(
      dc,
      RoundUi.centerY(dc),
      L10n.t(Rez.Strings.ConfigureSearching),
      Graphics.FONT_SMALL,
      Graphics.COLOR_LT_GRAY
    );
    _loadingAnimation.ensure(self, dc);
    RoundUi.drawMenuHint(dc);
  }
}

class CompanySearchLoadingDelegate extends WatchUi.BehaviorDelegate {
  function initialize() {
    BehaviorDelegate.initialize();
  }

  function onBack() as Boolean {
    CompanySearch.cancel();
    try {
      WatchUi.popView(WatchUi.SLIDE_RIGHT);
    } catch (ex) {
    }
    return true;
  }
}

class CompanyResultMenu extends WatchUi.Menu2 {
  function initialize(results as Lang.Array, emptyMsg as String, retry as Boolean) {
    Menu2.initialize({ :title => L10n.t(Rez.Strings.ConfigureSearchTitle) });
    if (results.size() == 0) {
      addEmptyItem(emptyMsg, retry);
      return;
    }
    var added = 0;
    for (var i = 0; i < results.size(); i++) {
      var item = results[i];
      if (!(item instanceof Lang.Dictionary)) {
        continue;
      }
      var d = item as Lang.Dictionary;
      var name = HttpSupport.stringField(d, "nombre");
      if (name.length() == 0) {
        name = HttpSupport.stringField(d, "baseurl");
      }
      var localidad = HttpSupport.stringField(d, "localidad");
      var provincia = HttpSupport.stringField(d, "provincia");
      var sub = localidad;
      if (provincia.length() > 0 && !provincia.equals(localidad)) {
        sub = sub.length() > 0 ? sub + " - " + provincia : provincia;
      }
      addItem(new WatchUi.MenuItem(name, sub.length() > 0 ? sub : null, i, null));
      added += 1;
    }
    if (added == 0) {
      addEmptyItem(emptyMsg, retry);
    }
  }

  function addEmptyItem(emptyMsg as String, retry as Boolean) as Void {
    var text = emptyMsg.length() > 0
      ? emptyMsg
      : L10n.t(Rez.Strings.ConfigureSearchNoResults);
    addItem(new WatchUi.MenuItem(text, null, null, null));
    if (retry) {
      addItem(new WatchUi.MenuItem(L10n.t(Rez.Strings.ConfigureRetry), null, -1, null));
    }
  }
}

class CompanyResultDelegate extends WatchUi.Menu2InputDelegate {
  var _results as Lang.Array;

  function initialize(results as Lang.Array) {
    Menu2InputDelegate.initialize();
    _results = results;
  }

  function onKey(evt as WatchUi.KeyEvent) as Boolean {
    return MenuInput.handleKey(evt);
  }

  function onBack() as Void {
    try {
      WatchUi.popView(WatchUi.SLIDE_RIGHT);
    } catch (ex) {
    }
  }

  function onSelect(item as WatchUi.MenuItem) as Void {
    var id = item.getId();
    if (!(id instanceof Lang.Number)) {
      return;
    }
    var idx = id as Lang.Number;
    if (idx == -1) {
      CompanySearch.retry();
      return;
    }
    if (idx < 0 || idx >= _results.size()) {
      return;
    }
    var chosen = _results[idx];
    if (!(chosen instanceof Lang.Dictionary)) {
      return;
    }
    var domain = HttpSupport.stringField(chosen as Lang.Dictionary, "baseurl");
    if (domain.length() == 0) {
      return;
    }
    Credentials.saveDomain(ApiConfig.normalizeDomain(domain));
    SessionStore.clearSession();
    CacheStore.clearAllData();
    UiState.resetError();
    UiState.clearBanner();
    try {
      WatchUi.popView(WatchUi.SLIDE_RIGHT);
    } catch (ex) {
    }
    WatchUi.requestUpdate();
  }
}
