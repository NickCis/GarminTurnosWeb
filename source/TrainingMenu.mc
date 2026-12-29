import Toybox.Lang;
import Toybox.WatchUi;

// Actions for the open training (Start button on the detail screen).
class TrainingMenu extends WatchUi.Menu2 {
  function initialize() {
    Menu2.initialize({ :title => L10n.t(Rez.Strings.MenuTitle) });
    addItem(new WatchUi.MenuItem(L10n.t(Rez.Strings.MarkDone), null, :markDone, null));
  }
}

class TrainingMenuDelegate extends WatchUi.Menu2InputDelegate {
  function initialize() {
    Menu2InputDelegate.initialize();
  }

  function onSelect(item as WatchUi.MenuItem) as Void {
    if (item.getId() != :markDone) {
      return;
    }
    // Replace the menu, so both answers return to the training.
    WatchUi.popView(WatchUi.SLIDE_IMMEDIATE);
    WatchUi.pushView(
      new WatchUi.Confirmation(L10n.t(Rez.Strings.MarkDoneConfirm)),
      new MarkDoneConfirmationDelegate(),
      WatchUi.SLIDE_LEFT
    );
  }
}

// The system closes the confirmation by itself after the answer.
class MarkDoneConfirmationDelegate extends WatchUi.ConfirmationDelegate {
  function initialize() {
    ConfirmationDelegate.initialize();
  }

  function onResponse(response as WatchUi.Confirm) as Boolean {
    if (response == WatchUi.CONFIRM_YES) {
      AppController.flows().markDone();
    }
    return true;
  }
}
