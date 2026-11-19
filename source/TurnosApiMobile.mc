import Toybox.Communications;
import Toybox.Lang;

class TurnosApiMobileClient {
  var _callback as Method or Null = null;
  var _loginCallback as Method or Null = null;
  var _ensureCallback as Method or Null = null;
  var _workout as Lang.Dictionary or Null = null;
  var _training as Lang.Dictionary or Null = null;

  function baseUrl() as String {
    return ApiConfig.baseUrl(Credentials.domain());
  }

  function headers() as Lang.Dictionary {
    var h = HttpSupport.jsonHeaders(false);
    h.put("X-Requested-With", "com.turnosweb.lite");
    return h;
  }

  function authFields() as Lang.Dictionary or Null {
    var app1 = SessionStore.getApp1();
    var app2 = SessionStore.getApp2();
    if (app1 == null || app2 == null) {
      return null;
    }
    return {
      "app1" => app1,
      "app2" => app2,
      "cookieios" => "",
      "en" => 0
    } as Lang.Dictionary;
  }

  function post(path as String, body as Lang.Dictionary, callback as Method) as Void {
    var req = new SimpleHttpRequest(
      baseUrl() + path,
      Communications.HTTP_REQUEST_METHOD_POST,
      headers(),
      body,
      callback
    );
    req.send();
  }

  function login(callback as Method) as Void {
    _loginCallback = callback;
    post(
      "/pwa/login",
      {
        "username" => Credentials.username(),
        "password" => Credentials.password(),
        "en" => 0
      } as Lang.Dictionary,
      method(:afterLogin)
    );
  }

  function afterLogin(args as Lang.Array) as Void {
    var cb = _loginCallback;
    _loginCallback = null;
    if (cb == null) {
      return;
    }
    var ok = args[0] as Boolean;
    var data = args[1];
    var code = args[2] as Number;
    var kind = args[3] as String;
    var msg = args[4] as String;
    if (!ok) {
      cb.invoke([false, data, code, kind, msg] as Lang.Array);
      return;
    }
    if (!(data instanceof Lang.Dictionary)) {
      cb.invoke([false, data, code, HttpSupport.KIND_PARSE, ""] as Lang.Array);
      return;
    }
    var d = data as Lang.Dictionary;
    if (!loginOk(d) || !parseCk(d)) {
      var err = loginError(d);
      if (err.length() == 0) {
        err = L10n.t(Rez.Strings.ErrorLoginNoSession);
      }
      cb.invoke([false, data, code, HttpSupport.KIND_API, err] as Lang.Array);
      return;
    }
    cb.invoke([true, data, code, HttpSupport.KIND_OK, ""] as Lang.Array);
  }

  function ensureSession(callback as Method) as Void {
    if (SessionStore.hasMobileSession()) {
      callback.invoke([true, null, 200, HttpSupport.KIND_OK, ""] as Lang.Array);
      return;
    }
    _ensureCallback = callback;
    login(method(:afterEnsureLogin));
  }

  function afterEnsureLogin(args as Lang.Array) as Void {
    var cb = _ensureCallback;
    _ensureCallback = null;
    if (cb != null) {
      cb.invoke(args);
    }
  }

  function fetchPrograms(callback as Method) as Void {
    _callback = callback;
    ensureSession(method(:afterEnsurePrograms));
  }

  function afterEnsurePrograms(args as Lang.Array) as Void {
    if (!(args[0] as Boolean)) {
      var cb = _callback;
      _callback = null;
      if (cb != null) {
        cb.invoke(args);
      }
      return;
    }
    var auth = authFields();
    if (auth == null) {
      var cb2 = _callback;
      _callback = null;
      if (cb2 != null) {
        cb2.invoke([false, null, 0, HttpSupport.KIND_AUTH, ""] as Lang.Array);
      }
      return;
    }
    post("/pwa2/panelmensajes", auth, method(:afterPrograms));
  }

  function afterPrograms(args as Lang.Array) as Void {
    var cb = _callback;
    _callback = null;
    if (cb == null) {
      return;
    }
    var ok = args[0] as Boolean;
    var code = args[2] as Number;
    var kind = args[3] as String;
    var msg = args[4] as String;
    if (!ok) {
      cb.invoke([false, null, code, kind, msg] as Lang.Array);
      return;
    }
    if (!(args[1] instanceof Lang.Dictionary)) {
      cb.invoke([false, args[1], code, HttpSupport.KIND_PARSE, ""] as Lang.Array);
      return;
    }
    var out = [] as Lang.Array;
    var w = (args[1] as Lang.Dictionary).get("w");
    if (w instanceof Lang.Array) {
      var arr = w as Lang.Array;
      for (var i = 0; i < arr.size(); i++) {
        var item = arr[i];
        if (!(item instanceof Lang.Dictionary)) {
          continue;
        }
        var d = item as Lang.Dictionary;
        var id = HttpSupport.stringField(d, "id");
        if (id.length() == 0) {
          continue;
        }
        out.add({
          "id" => id,
          "detalle" => HttpSupport.stringField(d, "detalle"),
          "kind" => "mobile",
          "bg" => HttpSupport.stringField(d, "bg")
        } as Lang.Dictionary);
      }
    }
    cb.invoke([true, out, code, HttpSupport.KIND_OK, ""] as Lang.Array);
  }

  function fetchList(workout as Lang.Dictionary, callback as Method) as Void {
    _callback = callback;
    _workout = workout;
    ensureSession(method(:afterEnsureList));
  }

  function afterEnsureList(args as Lang.Array) as Void {
    if (!(args[0] as Boolean)) {
      var cb = _callback;
      _callback = null;
      if (cb != null) {
        cb.invoke(args);
      }
      return;
    }
    var auth = authFields();
    if (auth == null || _workout == null) {
      var cb2 = _callback;
      _callback = null;
      if (cb2 != null) {
        cb2.invoke([false, null, 0, HttpSupport.KIND_AUTH, ""] as Lang.Array);
      }
      return;
    }
    var body = copyAuth(auth);
    body.put("id", HttpSupport.stringField(_workout, "id"));
    post("/pwa3/listtraining", body, method(:afterList));
  }

  function afterList(args as Lang.Array) as Void {
    var cb = _callback;
    _callback = null;
    _workout = null;
    if (cb == null) {
      return;
    }
    var ok = args[0] as Boolean;
    var code = args[2] as Number;
    var kind = args[3] as String;
    var msg = args[4] as String;
    if (!ok) {
      cb.invoke([false, null, code, kind, msg] as Lang.Array);
      return;
    }
    if (!(args[1] instanceof Lang.Dictionary)) {
      cb.invoke([false, args[1], code, HttpSupport.KIND_PARSE, ""] as Lang.Array);
      return;
    }
    var out = [] as Lang.Array;
    var l = (args[1] as Lang.Dictionary).get("l");
    if (l instanceof Lang.Array) {
      var arr = l as Lang.Array;
      for (var i = 0; i < arr.size(); i++) {
        var item = arr[i];
        if (!(item instanceof Lang.Dictionary)) {
          continue;
        }
        var d = item as Lang.Dictionary;
        var id = HttpSupport.stringField(d, "id");
        if (id.length() == 0) {
          continue;
        }
        out.add({
          "id" => id,
          "titulo" => HttpSupport.stringField(d, "titulo"),
          "fecha" => HttpSupport.stringField(d, "wod"),
          "wod" => HttpSupport.stringField(d, "wod"),
          "tipo_wod" => HttpSupport.stringField(d, "tipo_wod"),
          "kind" => "mobile"
        } as Lang.Dictionary);
      }
    }
    cb.invoke([true, out, code, HttpSupport.KIND_OK, ""] as Lang.Array);
  }

  function fetchDetail(training as Lang.Dictionary, callback as Method) as Void {
    _callback = callback;
    _training = training;
    ensureSession(method(:afterEnsureDetail));
  }

  function afterEnsureDetail(args as Lang.Array) as Void {
    if (!(args[0] as Boolean)) {
      var cb = _callback;
      _callback = null;
      if (cb != null) {
        cb.invoke(args);
      }
      return;
    }
    var auth = authFields();
    if (auth == null || _training == null) {
      var cb2 = _callback;
      _callback = null;
      if (cb2 != null) {
        cb2.invoke([false, null, 0, HttpSupport.KIND_AUTH, ""] as Lang.Array);
      }
      return;
    }
    var body = copyAuth(auth);
    body.put("id", HttpSupport.stringField(_training, "id"));
    body.put("wod", HttpSupport.stringField(_training, "wod"));
    body.put("tipo_wod", HttpSupport.stringField(_training, "tipo_wod"));
    body.put("tipo", 1);
    post("/pwa3/getplani", body, method(:afterDetail));
  }

  function afterDetail(args as Lang.Array) as Void {
    var cb = _callback;
    var training = _training;
    _callback = null;
    _training = null;
    if (cb == null) {
      return;
    }
    var ok = args[0] as Boolean;
    var code = args[2] as Number;
    var kind = args[3] as String;
    var msg = args[4] as String;
    if (!ok) {
      cb.invoke([false, null, code, kind, msg] as Lang.Array);
      return;
    }
    if (!(args[1] instanceof Lang.Dictionary)) {
      cb.invoke([false, args[1], code, HttpSupport.KIND_PARSE, ""] as Lang.Array);
      return;
    }
    var id = training != null ? HttpSupport.stringField(training, "id") : "";
    var l = (args[1] as Lang.Dictionary).get("l");
    var found = null;
    var first = null;
    if (l instanceof Lang.Array) {
      var arr = l as Lang.Array;
      for (var i = 0; i < arr.size(); i++) {
        var item = arr[i];
        if (!(item instanceof Lang.Dictionary)) {
          continue;
        }
        var d = item as Lang.Dictionary;
        if (first == null) {
          first = d;
        }
        if (HttpSupport.stringField(d, "id").equals(id)) {
          found = d;
          break;
        }
      }
    }
    var chosen = found != null ? found : first;
    if (chosen == null) {
      cb.invoke([false, args[1], code, HttpSupport.KIND_API, ""] as Lang.Array);
      return;
    }
    var d = chosen as Lang.Dictionary;
    cb.invoke([
      true,
      {
        "id" => HttpSupport.stringField(d, "id"),
        "titulo" => HttpSupport.stringField(d, "titulo"),
        "subtitulo" => "",
        "detalle" => HtmlUtil.cleanHtml(HttpSupport.stringField(d, "detalle"))
      } as Lang.Dictionary,
      code,
      HttpSupport.KIND_OK,
      ""
    ] as Lang.Array);
  }

  function copyAuth(auth as Lang.Dictionary) as Lang.Dictionary {
    return {
      "app1" => auth.get("app1"),
      "app2" => auth.get("app2"),
      "cookieios" => "",
      "en" => 0
    } as Lang.Dictionary;
  }

  function parseCk(data as Lang.Dictionary) as Boolean {
    var ck = data.get("ck");
    if (ck == null || !(ck instanceof Lang.Dictionary)) {
      return false;
    }
    var ckD = ck as Lang.Dictionary;
    var app1Raw = ckD.get("0");
    var app2Raw = ckD.get("1");
    if (app1Raw == null || app2Raw == null) {
      return false;
    }
    var app1 = toNumber(app1Raw);
    var app2 = app2Raw.toString();
    if (app1 == null || app2.length() == 0) {
      return false;
    }
    SessionStore.saveCk(app1, app2);
    return true;
  }

  function loginOk(data as Lang.Dictionary) as Boolean {
    var okVal = data.get("ok");
    if (okVal != null) {
      if (okVal instanceof Boolean) {
        return okVal as Boolean;
      }
      if (okVal instanceof Number) {
        return (okVal as Number) != 0;
      }
    }
    return parseCk(data);
  }

  function loginError(data as Lang.Dictionary) as String {
    return HttpSupport.stringField(data, "err");
  }

  function toNumber(v as Lang.Object) as Number or Null {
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
    return null;
  }
}

module TurnosApiMobile {
  var _client as TurnosApiMobileClient or Null = null;

  function client() as TurnosApiMobileClient {
    if (_client == null) {
      _client = new TurnosApiMobileClient();
    }
    return _client;
  }

  function login(callback as Method) as Void {
    client().login(callback);
  }

  function fetchPrograms(callback as Method) as Void {
    client().fetchPrograms(callback);
  }

  function fetchList(workout as Lang.Dictionary, callback as Method) as Void {
    client().fetchList(workout, callback);
  }

  function fetchDetail(training as Lang.Dictionary, callback as Method) as Void {
    client().fetchDetail(training, callback);
  }
}
