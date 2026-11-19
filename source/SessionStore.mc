import Toybox.Application.Storage;
import Toybox.Lang;

module SessionStore {
  const KEY_APP1 = "tw_app1";
  const KEY_APP2 = "tw_app2";
  const KEY_TOKEN = "tw_token";
  const KEY_COMPANY = "tw_company";
  const KEY_USER = "tw_user";

  function clearSession() as Void {
    safeDel(KEY_APP1);
    safeDel(KEY_APP2);
    safeDel(KEY_TOKEN);
    safeDel(KEY_COMPANY);
    safeDel(KEY_USER);
  }

  function saveCk(app1 as Number, app2 as String) as Void {
    safeSet(KEY_APP1, app1);
    safeSet(KEY_APP2, app2);
  }

  function hasMobileSession() as Boolean {
    return getApp1() != null && getApp2() != null;
  }

  function hasToken() as Boolean {
    var t = getToken();
    return t != null && t.length() > 0;
  }

  function hasSession() as Boolean {
    return hasToken() || hasMobileSession();
  }

  function getApp1() as Number or Null {
    try {
      var v = Storage.getValue(KEY_APP1);
      if (v == null) {
        return null;
      }
      if (v instanceof Number) {
        return v as Number;
      }
      if (v instanceof Float) {
        return (v as Float).toNumber();
      }
      if (v instanceof Long) {
        return (v as Long).toNumber();
      }
      if (v instanceof String) {
        return (v as String).toNumber();
      }
    } catch (ex) {
    }
    return null;
  }

  function getApp2() as String or Null {
    try {
      var v = Storage.getValue(KEY_APP2);
      if (v == null) {
        return null;
      }
      if (v instanceof String) {
        return v as String;
      }
      return v.toString();
    } catch (ex) {
    }
    return null;
  }

  function saveToken(token as String) as Void {
    safeSet(KEY_TOKEN, token);
  }

  function getToken() as String or Null {
    try {
      var v = Storage.getValue(KEY_TOKEN);
      if (v instanceof String) {
        var s = v as String;
        if (s.length() > 0) {
          return s;
        }
      }
    } catch (ex) {
    }
    return null;
  }

  function clearToken() as Void {
    safeDel(KEY_TOKEN);
  }

  function saveProfile(company as String, user as String) as Void {
    if (company != null && company.length() > 0) {
      safeSet(KEY_COMPANY, company);
    }
    if (user != null && user.length() > 0) {
      safeSet(KEY_USER, user);
    }
  }

  function companyName() as String {
    return storedString(KEY_COMPANY);
  }

  function userName() as String {
    return storedString(KEY_USER);
  }

  function storedString(key as String) as String {
    try {
      var v = Storage.getValue(key);
      if (v instanceof String) {
        return v as String;
      }
    } catch (ex) {
    }
    return "";
  }

  function safeSet(key as String, value as Lang.Object) as Void {
    try {
      Storage.setValue(key, value);
    } catch (ex) {
    }
  }

  function safeDel(key as String) as Void {
    try {
      Storage.deleteValue(key);
    } catch (e) {
    }
  }
}
