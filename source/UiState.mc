import Toybox.Lang;
import Toybox.System;

module UiState {
  var loading as Boolean = false;
  var starting as Boolean = false;
  var error as String or Null = null;
  var fromCache as Boolean = false;
  var banner as String or Null = null;
  var bannerWarning as Boolean = false;
  var refreshing as Boolean = false;
  var notice as String or Null = null;
  var noticeColor as Number = 0;
  var noticeMs as Number = 0;
  var noticeStart as Number = 0;

  function resetError() as Void {
    error = null;
    banner = null;
    bannerWarning = false;
    refreshing = false;
  }

  function setError(msg as String) as Void {
    error = msg;
    loading = false;
    fromCache = false;
    banner = null;
    bannerWarning = false;
    refreshing = false;
  }

  function setLoading(v as Boolean) as Void {
    loading = v;
    if (v) {
      error = null;
      fromCache = false;
      banner = null;
      bannerWarning = false;
      refreshing = false;
    }
  }

  function setReady(cached as Boolean) as Void {
    loading = false;
    error = null;
    fromCache = cached;
    banner = null;
    bannerWarning = false;
    refreshing = false;
  }

  function beginRefresh() as Void {
    error = null;
    loading = false;
    refreshing = true;
    banner = L10n.t(Rez.Strings.StatusRefreshing);
    bannerWarning = false;
  }

  function setStale(msg as String) as Void {
    loading = false;
    error = null;
    fromCache = true;
    refreshing = false;
    banner = msg;
    bannerWarning = true;
  }

  // Short message shown in place of the clock on the detail screen.
  // durationMs == 0 keeps it until it is replaced or cleared.
  function setNotice(msg as String, color as Number, durationMs as Number) as Void {
    notice = msg;
    noticeColor = color;
    noticeMs = durationMs;
    noticeStart = System.getTimer();
  }

  function clearNotice() as Void {
    notice = null;
  }

  // Time left for a temporary notice; 0 when there is nothing to expire.
  function noticeRemainingMs() as Number {
    if (currentNotice() == null || noticeMs == 0) {
      return 0;
    }
    return noticeMs - (System.getTimer() - noticeStart);
  }

  function currentNotice() as String or Null {
    if (notice != null && noticeMs > 0 && System.getTimer() - noticeStart >= noticeMs) {
      notice = null;
    }
    return notice;
  }

  function clearBanner() as Void {
    banner = null;
    bannerWarning = false;
    refreshing = false;
  }
}

module AppState {
  var workouts as Lang.Array = [] as Lang.Array;
  var trainings as Lang.Array = [] as Lang.Array;
  var selectedWorkout as Lang.Dictionary or Null = null;
  var selectedTraining as Lang.Dictionary or Null = null;
  var selectedWeek as Number = -2;
  var detailTitle as String = "";
  var detailBody as String = "";
  var detailLines as Lang.Array = [] as Lang.Array;
  var scrollOffset as Number = 0;

  function resetLists() as Void {
    workouts = [] as Lang.Array;
    trainings = [] as Lang.Array;
    selectedWorkout = null;
    selectedTraining = null;
    selectedWeek = -2;
    detailTitle = "";
    detailBody = "";
    detailLines = [] as Lang.Array;
    scrollOffset = 0;
  }

  function workoutId(item as Lang.Dictionary) as String {
    return dictString(item, "id");
  }

  function workoutLabel(item as Lang.Dictionary) as String {
    return HtmlUtil.cleanHtml(dictString(item, "detalle"));
  }

  function workoutsWithCleanLabels(source as Lang.Array) as Lang.Array {
    var out = [] as Lang.Array;
    for (var i = 0; i < source.size(); i++) {
      var item = source[i];
      if (item instanceof Lang.Dictionary) {
        var d = item as Lang.Dictionary;
        var clean = {} as Lang.Dictionary;
        var keys = d.keys();
        for (var k = 0; k < keys.size(); k++) {
          var key = keys[k];
          if (key instanceof String) {
            clean.put(key, d.get(key));
          }
        }
        clean.put("detalle", HtmlUtil.cleanHtml(dictString(d, "detalle")));
        out.add(clean);
      }
    }
    return out;
  }

  function trainingLabel(item as Lang.Dictionary) as String {
    var fecha = dictString(item, "fecha");
    var titulo = dictString(item, "titulo");
    return L10n.tf(Rez.Strings.TrainingLineFormat, [fecha, titulo] as Lang.Array);
  }

  function trainingSubtitle(item as Lang.Dictionary) as String {
    var fecha = dictString(item, "fecha");
    if (fecha.length() > 0) {
      return fecha;
    }
    var day = dictString(item, "diaNombre");
    if (day.length() > 0) {
      return day;
    }
    return "";
  }

  function trainingWeek(item as Lang.Dictionary) as Number {
    var v = dictString(item, "semana");
    if (v.length() == 0) {
      return -1;
    }
    var n = v.toNumber();
    if (n == null) {
      return -1;
    }
    return n as Number;
  }

  function trainingId(item as Lang.Dictionary) as String {
    return dictString(item, "id");
  }

  // Unique weeks present in the loaded plan, ascending.
  function trainingWeeks() as Lang.Array {
    var maxWeek = 0;
    for (var i = 0; i < trainings.size(); i++) {
      var item = trainings[i];
      if (item instanceof Lang.Dictionary) {
        var w = trainingWeek(item as Lang.Dictionary);
        if (w > maxWeek) {
          maxWeek = w;
        }
      }
    }
    var out = [] as Lang.Array;
    for (var w = 1; w <= maxWeek; w++) {
      if (weekSessionCount(w) > 0) {
        out.add(w);
      }
    }
    return out;
  }

  function weekSessionCount(week as Number) as Number {
    var count = 0;
    for (var i = 0; i < trainings.size(); i++) {
      var item = trainings[i];
      if (item instanceof Lang.Dictionary && trainingWeek(item as Lang.Dictionary) == week) {
        count += 1;
      }
    }
    return count;
  }

  function currentWeek() as Number {
    for (var i = 0; i < trainings.size(); i++) {
      var item = trainings[i];
      if (item instanceof Lang.Dictionary) {
        var raw = dictString(item as Lang.Dictionary, "semanaActual");
        if (raw.length() > 0) {
          var n = raw.toNumber();
          if (n != null) {
            return n as Number;
          }
        }
      }
    }
    if (selectedWorkout != null) {
      var raw2 = dictString(selectedWorkout, "semana_actual");
      if (raw2.length() > 0) {
        var n2 = raw2.toNumber();
        if (n2 != null) {
          return n2 as Number;
        }
      }
    }
    return -1;
  }

  function isToday(item as Lang.Dictionary) as Boolean {
    var v = item.get("hoy");
    if (v instanceof Lang.Boolean) {
      return v as Lang.Boolean;
    }
    if (v instanceof Lang.Number) {
      return (v as Lang.Number) != 0;
    }
    if (v instanceof Lang.String) {
      return (v as Lang.String).toLower().equals("true");
    }
    return false;
  }

  function dictString(d as Lang.Dictionary, key as String) as String {
    var v = d.get(key);
    if (v == null) {
      return "";
    }
    if (v instanceof String) {
      return v as String;
    }
    return v.toString();
  }
}
