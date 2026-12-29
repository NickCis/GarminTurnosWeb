import Toybox.Communications;
import Toybox.Lang;
import Toybox.System;

module HttpSupport {
  const KIND_OK = "ok";
  const KIND_AUTH = "auth";
  const KIND_NO_PHONE = "no_phone";
  const KIND_NETWORK = "network";
  const KIND_NOT_FOUND = "not_found";
  const KIND_SERVER = "server";
  const KIND_API = "api";
  const KIND_PARSE = "parse";

  function encode(value as String) as String {
    try {
      return Communications.encodeURL(value);
    } catch (ex) {
      return value;
    }
  }

  function isPhoneConnected() as Boolean {
    try {
      var v = System.getDeviceSettings().phoneConnected;
      if (v instanceof Lang.Boolean) {
        return v as Lang.Boolean;
      }
    } catch (ex) {
    }
    return true;
  }

  // True when the request never reached a server (no phone, no internet or
  // timeout). Trying another API generation cannot help in that case.
  function isOffline(code as Number) as Boolean {
    return (code <= -1 && code >= -5) ||
      code == -101 ||
      code == -103 ||
      code == Communications.BLE_CONNECTION_UNAVAILABLE ||
      code == Communications.NETWORK_REQUEST_TIMED_OUT ||
      code == -1003 ||
      code == -1004;
  }

  function kind(code as Number, data as Lang.Object or Null) as String {
    if (code < 0) {
      if (!isPhoneConnected()) {
        return KIND_NO_PHONE;
      }
      return KIND_NETWORK;
    }
    if (code == 401 || code == 403) {
      return KIND_AUTH;
    }
    if (code == 404) {
      return KIND_NOT_FOUND;
    }
    if (code >= 500) {
      return KIND_SERVER;
    }
    if (data == null) {
      return code >= 400 ? KIND_API : KIND_PARSE;
    }
    if (!(data instanceof Lang.Dictionary) && !(data instanceof Lang.Array)) {
      return KIND_PARSE;
    }
    if (data instanceof Lang.Dictionary) {
      var d = data as Lang.Dictionary;
      var okv = d.get("ok");
      if (okv != null && !truthy(okv)) {
        var codev = d.get("code");
        if (codev != null && codev.toString().toLower().equals("auth")) {
          return KIND_AUTH;
        }
        return KIND_API;
      }
    }
    if (code >= 400) {
      return KIND_API;
    }
    return KIND_OK;
  }

  function truthy(value as Lang.Object) as Boolean {
    if (value instanceof Lang.Boolean) {
      return value as Lang.Boolean;
    }
    if (value instanceof Lang.Number) {
      return (value as Lang.Number) != 0;
    }
    if (value instanceof Lang.String) {
      var s = (value as Lang.String).toLower();
      return s.equals("1") || s.equals("true") || s.equals("ok");
    }
    return false;
  }

  function message(data as Lang.Object or Null) as String {
    if (!(data instanceof Lang.Dictionary)) {
      return "";
    }
    var d = data as Lang.Dictionary;
    var keys = ["error", "err", "mensaje", "message"] as Lang.Array;
    for (var i = 0; i < keys.size(); i++) {
      var v = d.get(keys[i]);
      if (v != null && v instanceof Lang.String && (v as Lang.String).length() > 0) {
        return v as Lang.String;
      }
    }
    return "";
  }

  function payload(data as Lang.Object or Null) as Lang.Dictionary or Null {
    if (!(data instanceof Lang.Dictionary)) {
      return null;
    }
    var d = data as Lang.Dictionary;
    var p = d.get("data");
    if (p instanceof Lang.Dictionary) {
      return p as Lang.Dictionary;
    }
    return null;
  }

  function arrayField(d as Lang.Dictionary, key as String) as Lang.Array {
    var v = d.get(key);
    if (v instanceof Lang.Array) {
      return v as Lang.Array;
    }
    return [] as Lang.Array;
  }

  function dictField(d as Lang.Dictionary, key as String) as Lang.Dictionary or Null {
    var v = d.get(key);
    if (v instanceof Lang.Dictionary) {
      return v as Lang.Dictionary;
    }
    return null;
  }

  function stringField(d as Lang.Dictionary, key as String) as String {
    var v = d.get(key);
    if (v == null) {
      return "";
    }
    if (v instanceof Lang.String) {
      return v as Lang.String;
    }
    return v.toString();
  }

  function numberField(d as Lang.Dictionary, key as String) as Number or Null {
    var v = d.get(key);
    if (v instanceof Lang.Number) {
      return v as Lang.Number;
    }
    if (v instanceof Lang.Float) {
      return (v as Lang.Float).toNumber();
    }
    if (v instanceof Lang.Long) {
      return (v as Lang.Long).toNumber();
    }
    if (v instanceof Lang.String) {
      return (v as Lang.String).toNumber();
    }
    return null;
  }

  function baseHeaders(auth as Boolean) as Lang.Dictionary {
    var h = {
      "Accept" => "application/json"
    } as Lang.Dictionary;
    if (auth) {
      var token = SessionStore.getToken();
      if (token != null && token.length() > 0) {
        h.put("Authorization", "Bearer " + token);
      }
    }
    return h;
  }

  function jsonHeaders(auth as Boolean) as Lang.Dictionary {
    var h = baseHeaders(auth);
    h.put("Content-Type", Communications.REQUEST_CONTENT_TYPE_JSON);
    return h;
  }
}

class SimpleHttpRequest {
  var _url as String;
  var _method as Number;
  var _headers as Lang.Dictionary;
  var _body as Lang.Object or Null;
  var _callback as Method;

  function initialize(
    url as String,
    method as Number,
    headers as Lang.Dictionary,
    body as Lang.Object or Null,
    callback as Method
  ) {
    _url = url;
    _method = method;
    _headers = headers;
    _body = body;
    _callback = callback;
  }

  (:typecheck(false))
  function send() as Void {
    var opts = {
      :method => _method,
      :headers => _headers,
      :responseType => Communications.HTTP_RESPONSE_CONTENT_TYPE_JSON
    };
    HttpDebug.logRequest(_url, _body, opts);
    try {
      Communications.makeWebRequest(_url, _body, opts, method(:onResponse));
    } catch (ex) {
      onResponse(-1, null);
    }
  }

  (:typecheck(false))
  function onResponse(code as Number, data as Lang.Object or Null) as Void {
    HttpDebug.logResponse(_url, code, data);
    var k = HttpSupport.kind(code, data);
    _callback.invoke([
      k.equals(HttpSupport.KIND_OK),
      data,
      code,
      k,
      HttpSupport.message(data)
    ] as Lang.Array);
  }
}
