import Toybox.Graphics;
import Toybox.Lang;
import Toybox.WatchUi;

module ConfigureIds {
  const SEARCH = 0;
  const DOMAIN = 1;
  const USER = 2;
  const PASS = 3;
  const MODE = 4;
  const CONTINUE = 5;
}

module ConfigureFlow {
  function showIntro(transition as WatchUi.SlideType) as Void {
    try {
      var view = new ConfigureView();
      WatchUi.switchToView(view, new ConfigureDelegate(view), transition);
    } catch (ex) {
    }
  }
}

// One continuous scrollable surface: the first page is a full-screen
// explanation; scrolling down reveals the setup list.
class ConfigureView extends WatchUi.View {
  const PAGE_INTRO = 0;
  const PAGE_LIST = 1;
  const ITEM_COUNT = 6;

  var _page as Number = PAGE_INTRO;
  var _selected as Number = 0;

  function initialize() {
    View.initialize();
  }

  function onShow() as Void {
    refresh();
    CompanySearch.onConfigureShown();
    WatchUi.requestUpdate();
  }

  function refresh() as Void {
    if (_selected < 0) {
      _selected = 0;
    }
    if (_selected >= ITEM_COUNT) {
      _selected = ITEM_COUNT - 1;
    }
    WatchUi.requestUpdate();
  }

  function isIntro() as Boolean {
    return _page == PAGE_INTRO;
  }

  function showList() as Void {
    _page = PAGE_LIST;
    // The Start hint on the intro leads directly to "Search gym".
    _selected = ConfigureIds.SEARCH;
    WatchUi.requestUpdate();
  }

  function showIntro() as Void {
    _page = PAGE_INTRO;
    WatchUi.requestUpdate();
  }

  function move(delta as Number) as Void {
    if (_page != PAGE_LIST) {
      if (delta > 0) {
        showList();
      }
      return;
    }
    var next = _selected + delta;
    if (next < 0) {
      if (_selected == 0) {
        showIntro();
        return;
      }
      next = 0;
    }
    if (next >= ITEM_COUNT) {
      next = ITEM_COUNT - 1;
    }
    _selected = next;
    WatchUi.requestUpdate();
  }

  function activate() as Void {
    if (_page != PAGE_LIST) {
      showList();
      return;
    }
    if (_selected == ConfigureIds.SEARCH) {
      CompanySearch.openQueryPicker();
    } else if (_selected == ConfigureIds.DOMAIN) {
      CredentialFields.openPicker(CredentialFields.DOMAIN);
    } else if (_selected == ConfigureIds.USER) {
      CredentialFields.openPicker(CredentialFields.USERNAME);
    } else if (_selected == ConfigureIds.PASS) {
      CredentialFields.openPicker(CredentialFields.PASSWORD);
    } else if (_selected == ConfigureIds.MODE) {
      ApiConfig.setMode(ApiConfig.nextMode(ApiConfig.mode()));
      SessionStore.clearSession();
      CacheStore.clearAllData();
      AppState.resetLists();
      UiState.resetError();
      UiState.clearBanner();
      refresh();
    } else if (_selected == ConfigureIds.CONTINUE) {
      var id = firstMissingId();
      if (id >= 0) {
        _selected = id;
        WatchUi.requestUpdate();
        return;
      }
      AppController.loginFromConfigure();
    }
  }

  function firstMissingId() as Number {
    // Search gym is the recommended way to fill the domain.
    if (Credentials.domain().length() == 0) {
      return ConfigureIds.SEARCH;
    }
    if (Credentials.username().length() == 0) {
      return ConfigureIds.USER;
    }
    if (Credentials.password().length() == 0) {
      return ConfigureIds.PASS;
    }
    return -1;
  }

  function firstMissingLabel() as String {
    if (Credentials.domain().length() == 0) {
      return L10n.t(Rez.Strings.ConfigureDomain);
    }
    if (Credentials.username().length() == 0) {
      return L10n.t(Rez.Strings.ConfigureUsername);
    }
    if (Credentials.password().length() == 0) {
      return L10n.t(Rez.Strings.ConfigurePassword);
    }
    return "";
  }

  function isComplete() as Boolean {
    return firstMissingId() < 0;
  }

  function itemTitle(idx as Number) as String {
    if (idx == ConfigureIds.SEARCH) {
      return L10n.t(Rez.Strings.ConfigureSearchGym);
    }
    if (idx == ConfigureIds.DOMAIN) {
      return L10n.t(Rez.Strings.ConfigureDomain);
    }
    if (idx == ConfigureIds.USER) {
      return L10n.t(Rez.Strings.ConfigureUsername);
    }
    if (idx == ConfigureIds.PASS) {
      return L10n.t(Rez.Strings.ConfigurePassword);
    }
    if (idx == ConfigureIds.MODE) {
      return L10n.t(Rez.Strings.ConfigureApiMode);
    }
    return L10n.t(Rez.Strings.ConfigureContinue);
  }

  function itemSubtitle(idx as Number) as String {
    if (idx == ConfigureIds.SEARCH) {
      return "";
    }
    if (idx == ConfigureIds.DOMAIN) {
      return summary(Credentials.domain());
    }
    if (idx == ConfigureIds.USER) {
      return summary(Credentials.username());
    }
    if (idx == ConfigureIds.PASS) {
      var p = Credentials.password();
      return p.length() == 0 ? "" : "****";
    }
    if (idx == ConfigureIds.MODE) {
      return ApiConfig.modeLabel(ApiConfig.mode());
    }
    var missing = firstMissingLabel();
    if (missing.length() == 0) {
      return L10n.t(Rez.Strings.ConfigureDone);
    }
    return L10n.tf(Rez.Strings.ConfigureMissingFormat, [missing] as Lang.Array);
  }

  function summary(v as String) as String {
    if (v == null || v.length() == 0) {
      return "";
    }
    if (v.length() <= 18) {
      return v;
    }
    return v.substring(0, 15) + "...";
  }

  function onUpdate(dc as Graphics.Dc) as Void {
    dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_BLACK);
    dc.clear();
    if (_page == PAGE_INTRO) {
      drawIntro(dc);
    } else {
      drawList(dc);
    }
  }

  function drawIntro(dc as Graphics.Dc) as Void {
    var w = dc.getWidth();
    var h = dc.getHeight();

    RoundUi.drawStartHint(dc);

    dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
    dc.drawText(
      w / 2,
      26,
      Graphics.FONT_SMALL,
      L10n.t(Rez.Strings.ConfigureTitle),
      Graphics.TEXT_JUSTIFY_CENTER
    );

    var paragraphs = bodyParagraphs(L10n.t(Rez.Strings.ConfigureIntroBody));
    dc.setColor(Graphics.COLOR_LT_GRAY, Graphics.COLOR_TRANSPARENT);
    var y = 64;
    for (var i = 0; i < paragraphs.size(); i++) {
      y = drawParagraph(dc, paragraphs[i] as String, w - 56, y);
      y += 8;
    }

    RoundUi.drawDownChevron(dc, h - 34);
  }

  function bodyParagraphs(text as String) as Lang.Array {
    var out = [] as Lang.Array;
    var start = 0;
    var n = text.length();
    while (start <= n) {
      var end = HtmlUtil.findFrom(text, "\n", start);
      var stop = end == null ? n : end as Number;
      var paragraph = HtmlUtil.trim(text.substring(start, stop));
      if (paragraph.length() > 0) {
        out.add(paragraph);
      }
      if (stop >= n) {
        break;
      }
      start = stop + 1;
    }
    return out;
  }

  function drawParagraph(
    dc as Graphics.Dc,
    text as String,
    maxW as Number,
    startY as Number
  ) as Number {
    var wrapped = RoundUi.wrapTextLines(dc, text, Graphics.FONT_XTINY, maxW, 4);
    var lineH = dc.getFontHeight(Graphics.FONT_XTINY) + 5;
    var y = startY;
    for (var i = 0; i < wrapped.size(); i++) {
      var raw = wrapped[i];
      if (!(raw instanceof Lang.String)) {
        continue;
      }
      var line = raw as Lang.String;
      var pos = 0;
      var n = line.length();
      while (pos <= n) {
        var end = HtmlUtil.findFrom(line, "\n", pos);
        var stop = end == null ? n : end as Number;
        var piece = HtmlUtil.trim(line.substring(pos, stop));
        if (piece.length() > 0) {
          dc.drawText(
            dc.getWidth() / 2,
            y,
            Graphics.FONT_XTINY,
            piece,
            Graphics.TEXT_JUSTIFY_CENTER
          );
          y += lineH;
        }
        if (stop >= n) {
          break;
        }
        pos = stop + 1;
      }
    }
    return y;
  }

  function configEntries() as Lang.Array {
    var entries = [] as Lang.Array;
    entries.add(ListUi.headerEntry(L10n.t(Rez.Strings.ConfigureTitle)));
    for (var i = 0; i < ITEM_COUNT; i++) {
      var entry = ListUi.itemEntry(itemTitle(i), itemSubtitle(i), i);
      if (i == ConfigureIds.CONTINUE) {
        if (isComplete()) {
          entry.put("subtitleColor", Graphics.COLOR_GREEN);
        } else {
          entry.put("titleColor", Graphics.COLOR_LT_GRAY);
          entry.put("subtitleColor", Graphics.COLOR_RED);
        }
      }
      entries.add(entry);
    }
    return entries;
  }

  function drawList(dc as Graphics.Dc) as Void {
    // Same slot-list rendering used by workouts/trainings: title + subtitle
    // with the selection mark on the left.
    SlotListRender.drawSlots(dc, configEntries(), _selected + 1, 0, 0);
  }
}

class ConfigureDelegate extends WatchUi.BehaviorDelegate {
  var _view as ConfigureView;

  function initialize(view as ConfigureView) {
    BehaviorDelegate.initialize();
    _view = view;
  }

  function onStart() as Boolean {
    _view.activate();
    return true;
  }

  function onSelect() as Boolean {
    _view.activate();
    return true;
  }

  function onDown() as Boolean {
    if (_view.isIntro()) {
      _view.showList();
    } else {
      _view.move(1);
    }
    return true;
  }

  function onUp() as Boolean {
    if (!_view.isIntro()) {
      _view.move(-1);
    }
    return true;
  }

  function onNextPage() as Boolean {
    return onDown();
  }

  function onPreviousPage() as Boolean {
    return onUp();
  }

  function onBack() as Boolean {
    if (_view.isIntro()) {
      return true;
    }
    _view.showIntro();
    return true;
  }

  function onKey(evt as WatchUi.KeyEvent) as Boolean {
    var key = evt.getKey();
    if (key == WatchUi.KEY_START || key == WatchUi.KEY_ENTER) {
      _view.activate();
      return true;
    }
    if (key == WatchUi.KEY_DOWN) {
      if (_view.isIntro()) {
        _view.showList();
      } else {
        _view.move(1);
      }
      return true;
    }
    if (key == WatchUi.KEY_UP) {
      if (!_view.isIntro()) {
        _view.move(-1);
      }
      return true;
    }
    return false;
  }
}
