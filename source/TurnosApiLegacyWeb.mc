import Toybox.Communications;
import Toybox.Lang;

class TurnosApiLegacyWebClient {
  var _callback as Method or Null = null;
  var _workout as Lang.Dictionary or Null = null;
  var _training as Lang.Dictionary or Null = null;

  function baseUrl() as String {
    return ApiConfig.baseUrl(Credentials.domain());
  }

  function url(path as String, query as Lang.Dictionary) as String {
    var out = baseUrl() + path;
    var keys = query.keys();
    for (var i = 0; i < keys.size(); i++) {
      var key = keys[i];
      if (!(key instanceof String)) {
        continue;
      }
      var value = query.get(key);
      if (value == null) {
        continue;
      }
      var sep = i == 0 ? "?" : "&";
      out += sep + (key as String) + "=" + HttpSupport.encode(value.toString());
    }
    return out;
  }

  function get(path as String, query as Lang.Dictionary, callback as Method) as Void {
    var req = new SimpleHttpRequest(
      url(path, query),
      Communications.HTTP_REQUEST_METHOD_GET,
      HttpSupport.baseHeaders(true),
      null,
      callback
    );
    req.send();
  }

  function fetchPrograms(callback as Method) as Void {
    _callback = callback;
    get(
      "/v2/home",
      { "subdomain" => Credentials.domain() } as Lang.Dictionary,
      method(:afterPrograms)
    );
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
    var payload = HttpSupport.payload(args[1]);
    if (payload == null) {
      cb.invoke([false, args[1], code, HttpSupport.KIND_PARSE, ""] as Lang.Array);
      return;
    }
    var out = [] as Lang.Array;
    var programs = HttpSupport.arrayField(payload, "programas");
    for (var i = 0; i < programs.size(); i++) {
      var item = programs[i];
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
        "detalle" => HttpSupport.stringField(d, "nombre"),
        "kind" => "ent",
        "bg" => HttpSupport.stringField(d, "bg")
      } as Lang.Dictionary);
    }
    cb.invoke([true, out, code, HttpSupport.KIND_OK, ""] as Lang.Array);
  }

  function fetchList(workout as Lang.Dictionary, callback as Method) as Void {
    _callback = callback;
    _workout = workout;
    get(
      "/v2/entrenamiento/listado",
      {
        "subdomain" => Credentials.domain(),
        "tipo" => HttpSupport.stringField(workout, "id")
      } as Lang.Dictionary,
      method(:afterList)
    );
  }

  function afterList(args as Lang.Array) as Void {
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
    var payload = HttpSupport.payload(args[1]);
    if (payload == null) {
      cb.invoke([false, args[1], code, HttpSupport.KIND_PARSE, ""] as Lang.Array);
      return;
    }
    var out = [] as Lang.Array;
    var wods = HttpSupport.arrayField(payload, "wods");
    for (var i = 0; i < wods.size(); i++) {
      var item = wods[i];
      if (!(item instanceof Lang.Dictionary)) {
        continue;
      }
      var d = item as Lang.Dictionary;
      var id = HttpSupport.stringField(d, "id");
      if (id.length() == 0) {
        continue;
      }
      var fecha = HttpSupport.stringField(d, "fecha");
      var tipo = HttpSupport.stringField(d, "tipo");
      var tipoWod = HttpSupport.stringField(d, "tipo_wod");
      if (tipoWod.length() == 0) {
        tipoWod = tipo;
      }
      out.add({
        "id" => id,
        "titulo" => HttpSupport.stringField(d, "titulo"),
        "fecha" => fecha,
        "wod" => fecha,
        "tipo_wod" => tipoWod,
        "kind" => "ent",
        "bloqueado" => d.get("bloqueado")
      } as Lang.Dictionary);
    }
    cb.invoke([true, out, code, HttpSupport.KIND_OK, ""] as Lang.Array);
  }

  function fetchDetail(training as Lang.Dictionary, callback as Method) as Void {
    _callback = callback;
    _training = training;
    get(
      "/v2/entrenamiento/detalle",
      {
        "subdomain" => Credentials.domain(),
        "id" => HttpSupport.stringField(training, "id")
      } as Lang.Dictionary,
      method(:afterDetail)
    );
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
    var payload = HttpSupport.payload(args[1]);
    if (payload == null) {
      cb.invoke([false, args[1], code, HttpSupport.KIND_PARSE, ""] as Lang.Array);
      return;
    }
    var id = training != null ? HttpSupport.stringField(training, "id") : "";
    var wods = HttpSupport.arrayField(payload, "wods");
    var found = null;
    var first = null;
    for (var i = 0; i < wods.size(); i++) {
      var item = wods[i];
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
        "subtitulo" => HttpSupport.stringField(d, "tipo_nombre"),
        "detalle" => HtmlUtil.cleanHtml(HttpSupport.stringField(d, "contenido"))
      } as Lang.Dictionary,
      code,
      HttpSupport.KIND_OK,
      ""
    ] as Lang.Array);
  }
}

module TurnosApiLegacyWeb {
  var _client as TurnosApiLegacyWebClient or Null = null;

  function client() as TurnosApiLegacyWebClient {
    if (_client == null) {
      _client = new TurnosApiLegacyWebClient();
    }
    return _client;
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
