import Toybox.Lang;
import Toybox.WatchUi;

// Intermediate menu for the new training API: plan -> weeks -> sessions.
class WeeksView extends WatchUi.Menu2 {
  function initialize() {
    Menu2.initialize({ :title => L10n.t(Rez.Strings.WeeksTitle) });
    rebuild();
  }

  function onShow() as Void {
    rebuild();
    WatchUi.requestUpdate();
  }

  function rebuild() as Void {
    for (var i = 0; i < 40; i++) {
      if (deleteItem(0) == null) {
        break;
      }
    }
    var weeks = AppState.trainingWeeks();
    if (weeks.size() == 0) {
      addItem(new WatchUi.MenuItem(L10n.t(Rez.Strings.EmptyWeeks), null, null, null));
      setFooter(footerText());
      return;
    }
    var current = AppState.currentWeek();
    var focusIndex = -1;
    var itemIndex = 0;
    for (var j = 0; j < weeks.size(); j++) {
      var week = weeks[j];
      if (!(week instanceof Lang.Number)) {
        continue;
      }
      var n = week as Lang.Number;
      var count = AppState.weekSessionCount(n);
      var subtitle = L10n.tf(
        Rez.Strings.WeekSessionCountFormat,
        [count.toString()] as Lang.Array
      );
      if (n == current) {
        subtitle = L10n.t(Rez.Strings.WeekCurrentLabel) + " - " + subtitle;
        focusIndex = itemIndex;
      }
      addItem(new WatchUi.MenuItem(
        L10n.tf(Rez.Strings.WeekHeaderFormat, [n.toString()] as Lang.Array),
        subtitle,
        n,
        null
      ));
      itemIndex += 1;
    }
    setFooter(footerText());
    if (focusIndex >= 0) {
      try {
        setFocus(focusIndex);
      } catch (ex) {
      }
    }
  }

  function footerText() as String {
    if (UiState.error != null) {
      return UiState.error as String;
    }
    if (UiState.banner != null) {
      return UiState.banner as String;
    }
    return "";
  }
}

class WeeksDelegate extends WatchUi.Menu2InputDelegate {
  function initialize() {
    Menu2InputDelegate.initialize();
  }

  function onSelect(item as WatchUi.MenuItem) as Void {
    var id = item.getId();
    if (!(id instanceof Lang.Number)) {
      return;
    }
    AppController.flows().openWeek(id as Lang.Number);
  }

  function onBack() as Void {
    try {
      WatchUi.popView(WatchUi.SLIDE_RIGHT);
    } catch (ex) {
    }
    ItemListFactory.clearWeeksView();
    AppState.selectedWeek = -2;
    AppController.setScreen(AppController.SCREEN_WORKOUTS);
  }
}
