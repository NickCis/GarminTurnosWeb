import Toybox.Communications;
import Toybox.Lang;

class DirectoryApiClient {
  const HOST = "https://global.turnosweb.com/qr4fit/getempresas";
  const MAX_RESULTS = 15;

  var _callback as Method or Null = null;
  var _exact as String = "";
  var _text as String = "";
  var _lastOk as Boolean = false;
  var _lastData as Lang.Object or Null = null;
  var _lastCode as Number = 0;
  var _lastKind as String = "";
  var _lastMessage as String = "";

  function search(query as String, callback as Method) as Void {
    _callback = callback;
    _exact = ApiConfig.normalizeDomain(query);
    _text = HtmlUtil.trim(query).toLower();
    _lastOk = false;
    _lastData = null;
    _lastCode = 0;
    _lastKind = "";
    _lastMessage = "";
    if (_exact.length() == 0 && _text.length() == 0) {
      finish(false, [] as Lang.Array, 0, HttpSupport.KIND_API, "");
      return;
    }
    if (_exact.length() > 0 && isSubdomainLike(_exact)) {
      var url = HOST + "?sd=" + HttpSupport.encode(_exact);
      new SimpleHttpRequest(
        url,
        Communications.HTTP_REQUEST_METHOD_GET,
        HttpSupport.baseHeaders(false),
        null,
        method(:afterExact)
      ).send();
      return;
    }
    searchText();
  }

  function searchText() as Void {
    if (_text.length() < 2) {
      if (_exact.length() > 0) {
        lookupCompany();
      } else {
        finish(false, [] as Lang.Array, 0, HttpSupport.KIND_API, "");
      }
      return;
    }
    var url = HOST + "?q=" + HttpSupport.encode(_text) + "&d=";
    new SimpleHttpRequest(
      url,
      Communications.HTTP_REQUEST_METHOD_GET,
      HttpSupport.baseHeaders(false),
      null,
      method(:afterText)
    ).send();
  }

  function afterExact(args as Lang.Array) as Void {
    var ok = args[0] as Boolean;
    var data = args[1];
    var code = args[2] as Number;
    var kind = args[3] as String;
    var msg = args[4] as String;
    if (!ok) {
      remember(ok, data, code, kind, msg);
      searchText();
      return;
    }
    var companies = parseCompanies(data);
    var filtered = [] as Lang.Array;
    for (var i = 0; i < companies.size(); i++) {
      var c = companies[i];
      if (c instanceof Lang.Dictionary) {
        var base = HttpSupport.stringField(c as Lang.Dictionary, "baseurl").toLower();
        if (base.equals(_exact)) {
          filtered.add(c);
        }
      }
    }
    if (filtered.size() > 0) {
      finish(true, filtered, code, HttpSupport.KIND_OK, "");
      return;
    }
    remember(ok, data, code, kind, msg);
    searchText();
  }

  function afterText(args as Lang.Array) as Void {
    var ok = args[0] as Boolean;
    var data = args[1];
    var code = args[2] as Number;
    var kind = args[3] as String;
    var msg = args[4] as String;
    if (ok) {
      var companies = parseCompanies(data);
      if (companies.size() == 0 && _exact.length() > 0) {
        lookupCompany();
        return;
      }
      finish(true, companies, code, kind, msg);
      return;
    }
    if (_exact.length() > 0) {
      remember(ok, data, code, kind, msg);
      lookupCompany();
      return;
    }
    if (_lastKind.length() > 0) {
      finish(_lastOk, _lastData, _lastCode, _lastKind, _lastMessage);
    } else {
      finish(ok, data, code, kind, msg);
    }
  }

  function lookupCompany() as Void {
    if (_exact.length() == 0 || !isSubdomainLike(_exact)) {
      finishLastOrEmpty();
      return;
    }
    var url = "https://" + _exact + ".turnosweb.com/v2/auth/empresa?subdomain=" +
      HttpSupport.encode(_exact);
    new SimpleHttpRequest(
      url,
      Communications.HTTP_REQUEST_METHOD_GET,
      HttpSupport.baseHeaders(false),
      null,
      method(:afterCompany)
    ).send();
  }

  function finishLastOrEmpty() as Void {
    if (_lastKind.length() > 0) {
      finish(_lastOk, _lastData, _lastCode, _lastKind, _lastMessage);
    } else {
      finish(true, [] as Lang.Array, 200, HttpSupport.KIND_OK, "");
    }
  }

  function isSubdomainLike(value as String) as Boolean {
    if (value.length() == 0) {
      return false;
    }
    var allowed = "abcdefghijklmnopqrstuvwxyz0123456789-";
    for (var i = 0; i < value.length(); i++) {
      var c = value.substring(i, i + 1);
      if (allowed.find(c) == null) {
        return false;
      }
    }
    return true;
  }

  function afterCompany(args as Lang.Array) as Void {
    var ok = args[0] as Boolean;
    var code = args[2] as Number;
    var kind = args[3] as String;
    var msg = args[4] as String;
    if (ok) {
      var payload = HttpSupport.payload(args[1]);
      if (payload != null) {
        var subdomain = HttpSupport.stringField(payload, "subdomain");
        if (subdomain.length() == 0) {
          subdomain = _exact;
        }
        var company = {
          "id" => HttpSupport.stringField(payload, "id"),
          "etoken" => "",
          "nombre" => HttpSupport.stringField(payload, "nombre"),
          "direccion" => "",
          "localidad" => HttpSupport.stringField(payload, "localidad"),
          "provincia" => "",
          "baseurl" => subdomain
        } as Lang.Dictionary;
        var out = [] as Lang.Array;
        out.add(company);
        finish(true, out, code, HttpSupport.KIND_OK, "");
        return;
      }
    }
    if (_lastKind.length() > 0) {
      finish(_lastOk, _lastData, _lastCode, _lastKind, _lastMessage);
    } else {
      finish(ok, args[1], code, kind, msg);
    }
  }

  function remember(
    ok as Boolean,
    data as Lang.Object or Null,
    code as Number,
    kind as String,
    msg as String
  ) as Void {
    _lastOk = ok;
    _lastData = data;
    _lastCode = code;
    _lastKind = kind;
    _lastMessage = msg;
  }

  function finish(
    ok as Boolean,
    data as Lang.Object or Null,
    code as Number,
    kind as String,
    msg as String
  ) as Void {
    if (_callback == null) {
      return;
    }
    var cb = _callback;
    _callback = null;
    cb.invoke([ok, data, code, kind, msg] as Lang.Array);
  }

  function parseCompanies(data as Lang.Object or Null) as Lang.Array {
    var out = [] as Lang.Array;
    if (!(data instanceof Lang.Dictionary)) {
      return out;
    }
    var e = (data as Lang.Dictionary).get("e");
    if (e instanceof Lang.Dictionary) {
      var d = e as Lang.Dictionary;
      var keys = d.keys();
      for (var i = 0; i < keys.size() && out.size() < MAX_RESULTS; i++) {
        var v = d.get(keys[i]);
        if (v instanceof Lang.Dictionary) {
          var c = normalizeCompany(v as Lang.Dictionary);
          if (c != null) {
            out.add(c);
          }
        }
      }
    } else if (e instanceof Lang.Array) {
      var arr = e as Lang.Array;
      for (var j = 0; j < arr.size() && out.size() < MAX_RESULTS; j++) {
        var item = arr[j];
        if (item instanceof Lang.Dictionary) {
          var c2 = normalizeCompany(item as Lang.Dictionary);
          if (c2 != null) {
            out.add(c2);
          }
        }
      }
    }
    return out;
  }

  function normalizeCompany(d as Lang.Dictionary) as Lang.Dictionary or Null {
    var base = HttpSupport.stringField(d, "baseurl");
    if (base.length() == 0) {
      return null;
    }
    return {
      "id" => HttpSupport.stringField(d, "id"),
      "etoken" => HttpSupport.stringField(d, "etoken"),
      "nombre" => HttpSupport.stringField(d, "nombre"),
      "direccion" => HttpSupport.stringField(d, "direccion"),
      "localidad" => HttpSupport.stringField(d, "localidad"),
      "provincia" => HttpSupport.stringField(d, "provincia"),
      "baseurl" => base
    } as Lang.Dictionary;
  }
}

module DirectoryApi {
  var _client as DirectoryApiClient or Null = null;

  function client() as DirectoryApiClient {
    if (_client == null) {
      _client = new DirectoryApiClient();
    }
    return _client;
  }

  function search(query as String, callback as Method) as Void {
    client().search(query, callback);
  }
}
