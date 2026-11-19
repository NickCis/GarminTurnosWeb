import Toybox.Lang;
import Toybox.System;
import Toybox.WatchUi;

module CredentialFields {
  const DOMAIN = 0;
  const USERNAME = 1;
  const PASSWORD = 2;

  function initialValue(field as Number) as String {
    if (field == DOMAIN) {
      return Credentials.domain();
    }
    if (field == USERNAME) {
      return Credentials.username();
    }
    return Credentials.password();
  }

  function save(field as Number, value as String) as Void {
    if (field == DOMAIN) {
      Credentials.saveDomain(ApiConfig.normalizeDomain(value));
    } else if (field == USERNAME) {
      Credentials.saveUsername(value);
    } else {
      Credentials.savePassword(value);
    }
    SessionStore.clearSession();
    CacheStore.clearAllData();
    UiState.resetError();
    UiState.clearBanner();
  }

  function openPicker(field as Number) as Void {
    try {
      WatchUi.pushView(
        new WatchUi.TextPicker(initialValue(field)),
        new CredentialTextPickerDelegate(field),
        WatchUi.SLIDE_LEFT
      );
    } catch (ex) {
    }
  }
}

class CredentialTextPickerDelegate extends WatchUi.TextPickerDelegate {

  var _field as Number;

  function initialize(field as Number) {
    TextPickerDelegate.initialize();
    _field = field;
  }

  // The native TextPicker closes itself after these callbacks.
  // Do not call WatchUi.popView() here: it would pop the view below.
  function onTextEntered(text as String, changed as Boolean) as Boolean {
    System.println("[Picker] text entered");
    CredentialFields.save(_field, text);
    return true;
  }

  function onCancel() as Boolean {
    System.println("[Picker] cancel");
    return true;
  }
}
