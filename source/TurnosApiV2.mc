import Toybox.Communications;
import Toybox.Lang;
import Toybox.System;

class TurnosApiV2Client {
  var _loginCallback as Method or Null = null;
  var _dataCallback as Method or Null = null;
  var _planCallback as Method or Null = null;
  var _planWorkout as Lang.Dictionary or Null = null;
  var _detailCallback as Method or Null = null;
  var _resultCallback as Method or Null = null;

  function baseUrl() as String {
    return ApiConfig.baseUrl(Credentials.domain());
  }

  function buildUrl(path as String, query as Lang.Dictionary) as String {
    var url = baseUrl() + path;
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
      url += sep + (key as String) + "=" + HttpSupport.encode(value.toString());
    }
    return url;
  }

  function request(
    path as String,
    query as Lang.Dictionary,
    body as Lang.Object or Null,
    methodType as Number,
    auth as Boolean,
    callback as Method
  ) as Void {
    var req = {
      "url" => buildUrl(path, query),
      "body" => body,
      "method" => methodType,
      "auth" => auth,
      "callback" => callback,
      "retried" => false
    } as Lang.Dictionary;
    dispatch(req);
  }

  (:typecheck(false))
  function dispatch(req as Lang.Dictionary) as Void {
    var auth = req.get("auth") == true;
    var body = req.get("body");
    var headers = body != null ? HttpSupport.jsonHeaders(auth) : HttpSupport.baseHeaders(auth);
    var opts = {
      :method => req.get("method"),
      :headers => headers,
      :responseType => Communications.HTTP_RESPONSE_CONTENT_TYPE_JSON,
      :context => req
    };
    var url = req.get("url") as String;
    HttpDebug.logRequest(url, body, opts);
    try {
      Communications.makeWebRequest(url, body, opts, method(:onResponse));
    } catch (ex) {
      var k = HttpSupport.kind(-1, null);
      if (req.get("refresh") == true) {
        handleRefresh(req, k, -1, null);
      } else {
        deliver(req, k, -1, null);
      }
    }
  }

  (:typecheck(false))
  function onResponse(
    code as Number,
    data as Lang.Object or Null,
    context as Lang.Object or Null
  ) as Void {
    if (!(context instanceof Lang.Dictionary)) {
      return;
    }
    var req = context as Lang.Dictionary;
    var url = req.get("url") as String;
    HttpDebug.logResponse(url, code, data);
    var k = HttpSupport.kind(code, data);
    if (req.get("refresh") == true) {
      handleRefresh(req, k, code, data);
      return;
    }
    var auth = req.get("auth") == true;
    var retried = req.get("retried") == true;
    if (k.equals(HttpSupport.KIND_AUTH) && auth && !retried && SessionStore.hasToken()) {
      req.put("retried", true);
      refreshToken(req);
      return;
    }
    deliver(req, k, code, data);
  }

  function refreshToken(original as Lang.Dictionary) as Void {
    var req = {
      "url" => buildUrl(
        "/v2/auth/refresh",
        { "subdomain" => Credentials.domain() } as Lang.Dictionary
      ),
      "body" => null,
      "method" => Communications.HTTP_REQUEST_METHOD_GET,
      "auth" => true,
      "refresh" => true,
      "pending" => original,
      "retried" => true
    } as Lang.Dictionary;
    dispatch(req);
  }

  function handleRefresh(
    refreshReq as Lang.Dictionary,
    kind as String,
    code as Number,
    data as Lang.Object or Null
  ) as Void {
    var pending = refreshReq.get("pending");
    if (!(pending instanceof Lang.Dictionary)) {
      return;
    }
    var req = pending as Lang.Dictionary;
    if (!kind.equals(HttpSupport.KIND_OK)) {
      SessionStore.clearToken();
      deliver(req, HttpSupport.KIND_AUTH, code, null);
      return;
    }
    var payload = HttpSupport.payload(data);
    if (payload == null) {
      SessionStore.clearToken();
      deliver(req, HttpSupport.KIND_AUTH, code, null);
      return;
    }
    var token = HttpSupport.stringField(payload, "token");
    if (token.length() == 0) {
      SessionStore.clearToken();
      deliver(req, HttpSupport.KIND_AUTH, code, null);
      return;
    }
    SessionStore.saveToken(token);
    saveProfile(payload);
    dispatch(req);
  }

  function deliver(
    req as Lang.Dictionary,
    kind as String,
    code as Number,
    data as Lang.Object or Null
  ) as Void {
    var cb = req.get("callback");
    if (!(cb instanceof Method)) {
      return;
    }
    (cb as Method).invoke([
      kind.equals(HttpSupport.KIND_OK),
      data,
      code,
      kind,
      HttpSupport.message(data)
    ] as Lang.Array);
  }

  function saveProfile(payload as Lang.Dictionary) as Void {
    var company = "";
    var user = "";
    var empresa = HttpSupport.dictField(payload, "empresa");
    if (empresa != null) {
      company = HttpSupport.stringField(empresa, "nombre");
    }
    var usuario = HttpSupport.dictField(payload, "usuario");
    if (usuario != null) {
      user = HttpSupport.stringField(usuario, "nombre");
    }
    SessionStore.saveProfile(company, user);
  }

  function login(callback as Method) as Void {
    _loginCallback = callback;
    var domain = Credentials.domain();
    var body = {
      "subdomain" => domain,
      "username" => Credentials.username(),
      "password" => Credentials.password()
    } as Lang.Dictionary;
    request(
      "/v2/auth/login",
      {} as Lang.Dictionary,
      body,
      Communications.HTTP_REQUEST_METHOD_POST,
      false,
      method(:afterLogin)
    );
  }

  function afterLogin(args as Lang.Array) as Void {
    var ok = args[0] as Boolean;
    var code = args[2] as Number;
    if (!ok) {
      finishLogin(args);
      return;
    }
    var payload = HttpSupport.payload(args[1]);
    if (payload == null) {
      finishLogin([false, args[1], code, HttpSupport.KIND_PARSE, ""] as Lang.Array);
      return;
    }
    var token = HttpSupport.stringField(payload, "token");
    if (token.length() == 0) {
      finishLogin([false, args[1], code, HttpSupport.KIND_PARSE, ""] as Lang.Array);
      return;
    }
    SessionStore.saveToken(token);
    saveProfile(payload);
    finishLogin([true, args[1], code, HttpSupport.KIND_OK, ""] as Lang.Array);
  }

  function finishLogin(args as Lang.Array) as Void {
    if (_loginCallback == null) {
      return;
    }
    var cb = _loginCallback;
    _loginCallback = null;
    cb.invoke(args);
  }

  function fetchTraining(callback as Method) as Void {
    _dataCallback = callback;
    request(
      "/v2/training",
      { "subdomain" => Credentials.domain() } as Lang.Dictionary,
      null,
      Communications.HTTP_REQUEST_METHOD_GET,
      true,
      method(:afterTraining)
    );
  }

  function afterTraining(args as Lang.Array) as Void {
    var ok = args[0] as Boolean;
    var code = args[2] as Number;
    var kind = args[3] as String;
    var msg = args[4] as String;
    var cb = _dataCallback;
    _dataCallback = null;
    if (cb == null) {
      return;
    }
    if (!ok) {
      cb.invoke([false, null, code, kind, msg] as Lang.Array);
      return;
    }
    var payload = HttpSupport.payload(args[1]);
    if (payload == null) {
      cb.invoke([false, args[1], code, HttpSupport.KIND_PARSE, ""] as Lang.Array);
      return;
    }
    var workouts = normalizeWorkouts(payload);
    cb.invoke([true, workouts, code, HttpSupport.KIND_OK, ""] as Lang.Array);
  }

  function fetchPlan(workout as Lang.Dictionary, callback as Method) as Void {
    var sessions = workout.get("sessions");
    if (sessions instanceof Lang.Array) {
      callback.invoke([
        true,
        normalizeSessionsFromHoy(sessions as Lang.Array, workout),
        200,
        HttpSupport.KIND_OK,
        ""
      ] as Lang.Array);
      return;
    }
    var asignacionId = HttpSupport.stringField(workout, "asignacion_id");
    var planId = HttpSupport.stringField(workout, "plan_id");
    var singleEnt = HttpSupport.stringField(workout, "entrenamiento_id");
    if (planId.length() == 0 && singleEnt.length() > 0) {
      callback.invoke([true, singleSession(workout), 200, HttpSupport.KIND_OK, ""] as Lang.Array);
      return;
    }
    var query = { "subdomain" => Credentials.domain() } as Lang.Dictionary;
    if (asignacionId.length() > 0) {
      query.put("asignacion_id", asignacionId);
    } else {
      query.put("id", planId);
    }
    _planCallback = callback;
    _planWorkout = workout;
    request(
      "/v2/training/plan",
      query,
      null,
      Communications.HTTP_REQUEST_METHOD_GET,
      true,
      method(:afterPlan)
    );
  }

  function afterPlan(args as Lang.Array) as Void {
    var cb = _planCallback;
    var workout = _planWorkout;
    _planCallback = null;
    _planWorkout = null;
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
    var sessions = normalizePlanSessions(payload, workout);
    cb.invoke([true, sessions, code, HttpSupport.KIND_OK, ""] as Lang.Array);
  }

  function fetchDetail(training as Lang.Dictionary, callback as Method) as Void {
    var query = {
      "subdomain" => Credentials.domain(),
      "id" => HttpSupport.stringField(training, "id")
    } as Lang.Dictionary;
    var asignacionId = HttpSupport.stringField(training, "asignacion_id");
    if (asignacionId.length() > 0) {
      query.put("asignacion_id", asignacionId);
    }
    _detailCallback = callback;
    request(
      "/v2/training/entrenamiento",
      query,
      null,
      Communications.HTTP_REQUEST_METHOD_GET,
      true,
      method(:afterDetail)
    );
  }

  function afterDetail(args as Lang.Array) as Void {
    var cb = _detailCallback;
    _detailCallback = null;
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
    var detail = normalizeDetail(payload);
    if (detail == null) {
      cb.invoke([false, args[1], code, HttpSupport.KIND_API, ""] as Lang.Array);
      return;
    }
    cb.invoke([true, detail, code, HttpSupport.KIND_OK, ""] as Lang.Array);
  }

  // Stores the result "Hecho" for today, like the web does.
  function markDone(training as Lang.Dictionary, callback as Method) as Void {
    var body = {
      "subdomain" => Credentials.domain(),
      "entrenamiento_id" => HttpSupport.numberField(training, "id"),
      "resultado" => "Hecho",
      "rx" => 0,
      "escala" => "",
      "comentario" => ""
    } as Lang.Dictionary;
    var asignacionId = HttpSupport.numberField(training, "asignacion_id");
    if (asignacionId != null) {
      body.put("asignacion_id", asignacionId);
    }
    _resultCallback = callback;
    request(
      "/v2/training/resultado",
      {} as Lang.Dictionary,
      body,
      Communications.HTTP_REQUEST_METHOD_POST,
      true,
      method(:afterMarkDone)
    );
  }

  function afterMarkDone(args as Lang.Array) as Void {
    var cb = _resultCallback;
    _resultCallback = null;
    if (cb != null) {
      cb.invoke(args);
    }
  }

  function normalizeWorkouts(payload as Lang.Dictionary) as Lang.Array {
    var out = [] as Lang.Array;
    var seen = {} as Lang.Dictionary;
    var planesById = {} as Lang.Dictionary;
    var allPlanes = HttpSupport.arrayField(payload, "planes");
    var sessionNames = sessionNamesFromPlanes(allPlanes);
    for (var pi = 0; pi < allPlanes.size(); pi++) {
      var p = allPlanes[pi];
      if (p instanceof Lang.Dictionary) {
        var aid = HttpSupport.stringField(p as Lang.Dictionary, "asignacion_id");
        if (aid.length() > 0) {
          planesById.put(aid, p);
        }
      }
    }
    var assignments = HttpSupport.arrayField(payload, "asignaciones");
    for (var i = 0; i < assignments.size(); i++) {
      var a = assignments[i];
      if (!(a instanceof Lang.Dictionary)) {
        continue;
      }
      var d = a as Lang.Dictionary;
      var id = HttpSupport.stringField(d, "id");
      if (id.length() == 0 || seen.get(id) != null) {
        continue;
      }
      var planId = HttpSupport.stringField(d, "plan_id");
      var entId = HttpSupport.stringField(d, "entrenamiento_id");
      if (planId.length() == 0 && entId.length() == 0) {
        continue;
      }
      var name = planId.length() > 0
        ? HttpSupport.stringField(d, "plan")
        : HttpSupport.stringField(d, "entrenamiento");
      if (name.length() == 0) {
        name = L10n.t(Rez.Strings.WorkoutsTitle);
      }
      var current = currentWeekInfo(planesById.get(id));
      out.add({
        "id" => id,
        "detalle" => name,
        "kind" => "v2",
        "asignacion_id" => id,
        "plan_id" => planId,
        "entrenamiento_id" => entId,
        "semanas" => HttpSupport.stringField(d, "semanas"),
        "tipo" => HttpSupport.stringField(d, "tipo"),
        "origen" => HttpSupport.stringField(d, "origen"),
        "fecha_inicio" => HttpSupport.stringField(d, "fecha_inicio"),
        "fecha_fin" => HttpSupport.stringField(d, "fecha_fin"),
        "semana_actual" => current.get("semana"),
        "hoy_dia" => current.get("dia"),
        "hoy_entrenamiento_id" => current.get("entrenamiento_id"),
        "session_names" => sessionNames
      } as Lang.Dictionary);
      seen.put(id, true);
    }

    if (out.size() == 0) {
      var planes = HttpSupport.arrayField(payload, "planes");
      for (var j = 0; j < planes.size(); j++) {
        var p = planes[j];
        if (!(p instanceof Lang.Dictionary)) {
          continue;
        }
        var pd = p as Lang.Dictionary;
        var aid = HttpSupport.stringField(pd, "asignacion_id");
        if (aid.length() == 0 || seen.get(aid) != null) {
          continue;
        }
        var current2 = currentWeekInfo(pd);
        out.add({
          "id" => aid,
          "detalle" => HttpSupport.stringField(pd, "plan"),
          "kind" => "v2",
          "asignacion_id" => aid,
          "plan_id" => "",
          "entrenamiento_id" => "",
          "semanas" => HttpSupport.stringField(pd, "semanas"),
          "tipo" => "",
          "origen" => "",
          "fecha_inicio" => "",
          "fecha_fin" => "",
          "semana_actual" => current2.get("semana"),
          "hoy_dia" => current2.get("dia"),
          "hoy_entrenamiento_id" => current2.get("entrenamiento_id"),
          "session_names" => sessionNames
        } as Lang.Dictionary);
        seen.put(aid, true);
      }
    }

    if (out.size() == 0) {
      var hoy = HttpSupport.dictField(payload, "hoy");
      if (hoy != null) {
        var ents = HttpSupport.arrayField(hoy, "entrenamientos");
        if (ents.size() > 0) {
          out.add({
            "id" => "hoy",
            "detalle" => L10n.t(Rez.Strings.TodayPlan),
            "kind" => "v2",
            "asignacion_id" => "",
            "plan_id" => "",
            "entrenamiento_id" => "",
            "semanas" => "",
            "tipo" => "",
            "origen" => "",
            "fecha_inicio" => "",
            "fecha_fin" => "",
            "sessions" => ents
          } as Lang.Dictionary);
        }
      }
    }
    return out;
  }

  function sessionNamesFromPlanes(planes as Lang.Array) as Lang.Dictionary {
    var out = {} as Lang.Dictionary;
    for (var i = 0; i < planes.size(); i++) {
      var p = planes[i];
      if (!(p instanceof Lang.Dictionary)) {
        continue;
      }
      var pd = p as Lang.Dictionary;
      var days = HttpSupport.arrayField(pd, "dias");
      for (var j = 0; j < days.size(); j++) {
        var d = days[j];
        if (!(d instanceof Lang.Dictionary)) {
          continue;
        }
        var dd = d as Lang.Dictionary;
        var eid = HttpSupport.stringField(dd, "entrenamiento_id");
        var name = HttpSupport.stringField(dd, "entrenamiento");
        if (eid.length() > 0 && name.length() > 0) {
          out.put(eid, name);
        }
      }
    }
    return out;
  }

  function currentWeekInfo(plan as Lang.Object or Null) as Lang.Dictionary {
    var out = {
      "semana" => "",
      "dia" => "",
      "entrenamiento_id" => ""
    } as Lang.Dictionary;
    if (!(plan instanceof Lang.Dictionary)) {
      return out;
    }
    var p = plan as Lang.Dictionary;
    out.put("semana", HttpSupport.stringField(p, "semana"));
    var days = HttpSupport.arrayField(p, "dias");
    for (var i = 0; i < days.size(); i++) {
      var d = days[i];
      if (!(d instanceof Lang.Dictionary)) {
        continue;
      }
      var dd = d as Lang.Dictionary;
      var today = dd.get("hoy");
      if (today != null && HttpSupport.truthy(today)) {
        out.put("dia", HttpSupport.stringField(dd, "dia"));
        out.put("entrenamiento_id", HttpSupport.stringField(dd, "entrenamiento_id"));
        break;
      }
    }
    return out;
  }

  function singleSession(workout as Lang.Dictionary) as Lang.Array {
    var out = [] as Lang.Array;
    out.add({
      "id" => HttpSupport.stringField(workout, "entrenamiento_id"),
      "titulo" => HttpSupport.stringField(workout, "detalle"),
      "fecha" => "",
      "semana" => "",
      "dia" => "",
      "diaNombre" => "",
      "asignacion_id" => HttpSupport.stringField(workout, "asignacion_id"),
      "kind" => "v2",
      "formato" => "",
      "duracion_min" => "",
      "notas" => "",
      "semanaActual" => HttpSupport.stringField(workout, "semana_actual"),
      "hoy" => true
    } as Lang.Dictionary);
    return out;
  }

  function normalizeSessionsFromHoy(
    sessions as Lang.Array,
    workout as Lang.Dictionary
  ) as Lang.Array {
    var out = [] as Lang.Array;
    for (var i = 0; i < sessions.size(); i++) {
      var item = sessions[i];
      if (!(item instanceof Lang.Dictionary)) {
        continue;
      }
      var d = item as Lang.Dictionary;
      var id = HttpSupport.stringField(d, "entrenamiento_id");
      if (id.length() == 0) {
        id = HttpSupport.stringField(d, "id");
      }
      if (id.length() == 0) {
        continue;
      }
      out.add({
        "id" => id,
        "titulo" => HttpSupport.stringField(d, "nombre"),
        "fecha" => "",
        "semana" => HttpSupport.stringField(d, "semana"),
        "dia" => "",
        "diaNombre" => "",
        "asignacion_id" => HttpSupport.stringField(d, "asignacion_id"),
        "kind" => "v2",
        "formato" => HttpSupport.stringField(d, "formato"),
        "duracion_min" => HttpSupport.stringField(d, "duracion_min"),
        "notas" => "",
        "semanaActual" => HttpSupport.stringField(d, "semana"),
        "hoy" => true
      } as Lang.Dictionary);
    }
    return out;
  }

  function normalizePlanSessions(
    payload as Lang.Dictionary,
    workout as Lang.Dictionary
  ) as Lang.Array {
    var out = [] as Lang.Array;
    var asignacionId = workout != null ? HttpSupport.stringField(workout, "asignacion_id") : "";
    var currentWeek = HttpSupport.numberField(payload, "semana_actual");
    if (currentWeek == null) {
      var rawWeek = HttpSupport.stringField(workout, "semana_actual");
      if (rawWeek.length() > 0) {
        currentWeek = rawWeek.toNumber();
      }
    }
    var todayEntId = HttpSupport.stringField(workout, "hoy_entrenamiento_id");
    var currentDay = HttpSupport.numberField(payload, "dia_actual");
    if (currentDay == null) {
      var rawDay = HttpSupport.stringField(workout, "hoy_dia");
      if (rawDay.length() > 0) {
        currentDay = rawDay.toNumber();
      }
    }
    var names = workout.get("session_names");
    var weeks = HttpSupport.arrayField(payload, "semanas");
    for (var i = 0; i < weeks.size(); i++) {
      var w = weeks[i];
      if (!(w instanceof Lang.Dictionary)) {
        continue;
      }
      var wd = w as Lang.Dictionary;
      var week = HttpSupport.numberField(wd, "semana");
      var weekStr = week == null ? "" : week.toString();
      var days = HttpSupport.arrayField(wd, "dias");
      for (var j = 0; j < days.size(); j++) {
        var day = days[j];
        if (!(day instanceof Lang.Dictionary)) {
          continue;
        }
        var dd = day as Lang.Dictionary;
        var dayNum = HttpSupport.numberField(dd, "dia");
        var dayName = HttpSupport.stringField(dd, "nombre");
        var ents = HttpSupport.arrayField(dd, "entrenamientos");
        for (var k = 0; k < ents.size(); k++) {
          var e = ents[k];
          if (!(e instanceof Lang.Dictionary)) {
            continue;
          }
          var ed = e as Lang.Dictionary;
          var entId = HttpSupport.stringField(ed, "entrenamiento_id");
          if (entId.length() == 0) {
            continue;
          }
          var rawName = HttpSupport.stringField(ed, "nombre");
          var name = rawName;
          if (name.length() == 0) {
            name = HttpSupport.stringField(ed, "entrenamiento");
          }
          if (name.length() == 0) {
            name = HttpSupport.stringField(ed, "titulo");
          }
          if (name.length() == 0 && names instanceof Lang.Dictionary) {
            var mapped = (names as Lang.Dictionary).get(entId);
            if (mapped instanceof Lang.String) {
              name = mapped as Lang.String;
            }
          }
          if (name.length() == 0) {
            name = dayName;
          }
          if (name.length() == 0) {
            name = L10n.t(Rez.Strings.TrainingsTitle);
          }
          System.println(
            "[Plan] id=" + entId + " nombre=" + rawName +
            " day=" + dayName + " -> " + name
          );
          var isToday = todayEntId.length() > 0 && entId.equals(todayEntId) &&
            (currentWeek == null || week == currentWeek);
          if (!isToday && currentWeek != null && currentDay != null &&
              week == currentWeek && dayNum != null && dayNum == currentDay) {
            isToday = true;
          }
          out.add({
            "id" => entId,
            "titulo" => name,
            "fecha" => "",
            "semana" => weekStr,
            "dia" => dayNum == null ? "" : dayNum.toString(),
            "diaNombre" => dayName,
            "asignacion_id" => asignacionId,
            "kind" => "v2",
            "formato" => HttpSupport.stringField(ed, "formato"),
            "duracion_min" => HttpSupport.stringField(ed, "duracion_min"),
            "ejercicios" => HttpSupport.stringField(ed, "ejercicios"),
            "notas" => HttpSupport.stringField(ed, "notas"),
            "semanaActual" => currentWeek == null ? "" : currentWeek.toString(),
            "hoy" => isToday
          } as Lang.Dictionary);
        }
      }
    }
    return out;
  }

  function normalizeDetail(payload as Lang.Dictionary) as Lang.Dictionary or Null {
    var ent = HttpSupport.dictField(payload, "entrenamiento");
    if (ent == null) {
      return null;
    }
    var id = HttpSupport.stringField(ent, "id");
    var title = HttpSupport.stringField(ent, "nombre");
    var body = "";
    var html = HttpSupport.stringField(ent, "descripcion_html");
    var plain = HttpSupport.stringField(ent, "descripcion");
    if (html.length() > 0) {
      body = HtmlUtil.cleanHtml(html);
    } else if (plain.length() > 0) {
      body = HtmlUtil.cleanHtml(plain);
    }

    // Shown as the first body line; the header only has the name and the clock.
    var meta = "";
    var formato = HttpSupport.stringField(ent, "formato");
    if (formato.length() > 0) {
      meta = appendPart(meta, formato);
    }
    var cap = HttpSupport.stringField(ent, "time_cap_min");
    if (cap.length() > 0) {
      meta = appendPart(meta, "Time cap " + cap + "'");
    }
    var rondas = HttpSupport.stringField(ent, "rondas");
    if (rondas.length() > 0) {
      meta = appendPart(meta, rondas + " rondas");
    }
    var duracion = HttpSupport.stringField(ent, "duracion_min");
    if (duracion.length() > 0) {
      meta = appendPart(meta, duracion + " min");
    }

    if (meta.length() > 0) {
      body = body.length() > 0 ? meta + "\n" + body : meta;
    }

    var blocks = HttpSupport.arrayField(ent, "bloques");
    for (var i = 0; i < blocks.size(); i++) {
      var b = blocks[i];
      if (!(b instanceof Lang.Dictionary)) {
        continue;
      }
      var bd = b as Lang.Dictionary;
      var bname = HttpSupport.stringField(bd, "nombre");
      if (bname.length() > 0 && !bname.equals("Ejercicios")) {
        body = appendLine(body, "");
        body = appendLine(body, bname);
      }
      var notes = HttpSupport.stringField(bd, "notas");
      if (notes.length() > 0) {
        body = appendLine(body, notes);
      }
      var items = HttpSupport.arrayField(bd, "items");
      for (var j = 0; j < items.size(); j++) {
        var item = items[j];
        if (item instanceof Lang.Dictionary) {
          body = appendLine(body, formatExercise(item as Lang.Dictionary));
        }
      }
    }
    return {
      "id" => id,
      "titulo" => title,
      "subtitulo" => HttpSupport.stringField(ent, "tipo_nombre"),
      "detalle" => body
    } as Lang.Dictionary;
  }

  function formatExercise(d as Lang.Dictionary) as String {
    var series = HttpSupport.stringField(d, "series");
    var reps = HttpSupport.stringField(d, "repeticiones");
    var name = HttpSupport.stringField(d, "nombre");
    var line = "";
    if (series.length() > 0) {
      line += series + "x";
    }
    if (reps.length() > 0) {
      line += reps + " ";
    }
    line += name;
    var carga = HttpSupport.stringField(d, "carga");
    if (carga.length() > 0) {
      line = appendPart(line, carga);
    }
    var descanso = HttpSupport.stringField(d, "descanso");
    if (descanso.length() > 0) {
      line = appendPart(line, "desc " + descanso);
    }
    var tempo = HttpSupport.stringField(d, "tempo");
    if (tempo.length() > 0) {
      line = appendPart(line, "tempo " + tempo);
    }
    var distancia = HttpSupport.stringField(d, "distancia");
    if (distancia.length() > 0) {
      line = appendPart(line, distancia);
    }
    var dur = HttpSupport.stringField(d, "duracion");
    if (dur.length() > 0) {
      line = appendPart(line, dur);
    }
    var notas = HttpSupport.stringField(d, "notas");
    if (notas.length() > 0) {
      line += " (" + notas + ")";
    }
    return line;
  }

  function appendPart(base as String, part as String) as String {
    if (base.length() == 0) {
      return part;
    }
    return base + " - " + part;
  }

  function appendLine(body as String, line as String) as String {
    if (line.length() == 0) {
      return body;
    }
    if (body.length() == 0) {
      return line;
    }
    return body + "\n" + line;
  }
}

module TurnosApiV2 {
  var _client as TurnosApiV2Client or Null = null;

  function client() as TurnosApiV2Client {
    if (_client == null) {
      _client = new TurnosApiV2Client();
    }
    return _client;
  }

  function login(callback as Method) as Void {
    client().login(callback);
  }

  function fetchTraining(callback as Method) as Void {
    client().fetchTraining(callback);
  }

  function fetchPlan(workout as Lang.Dictionary, callback as Method) as Void {
    client().fetchPlan(workout, callback);
  }

  function markDone(training as Lang.Dictionary, callback as Method) as Void {
    client().markDone(training, callback);
  }

  function fetchDetail(training as Lang.Dictionary, callback as Method) as Void {
    client().fetchDetail(training, callback);
  }
}
