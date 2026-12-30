import Toybox.Application.Storage;
import Toybox.Lang;

module CacheStore {
  const KEY_PANEL_PREFIX = "cache_panel_";
  const KEY_LIST_PREFIX = "cache_list_";
  const KEY_PLANI_PREFIX = "cache_plani_";
  const KEY_LIST_INDEX_PREFIX = "cache_list_index_";
  const KEY_PLANI_INDEX_PREFIX = "cache_plani_index_";

  // Pre-1.2 cache keys, removed on logout/upgrade.
  const KEY_LEGACY_PANEL = "cache_panel";
  const KEY_LEGACY_LIST_INDEX = "cache_list_index";
  const KEY_LEGACY_PLANI_INDEX = "cache_plani_index";

  function tag() as String {
    return ApiConfig.cacheTag();
  }

  function panelKey() as String {
    return KEY_PANEL_PREFIX + tag();
  }

  function listKey(workoutId as String) as String {
    return KEY_LIST_PREFIX + tag() + "_" + workoutId;
  }

  function planiKey(trainingId as String) as String {
    return KEY_PLANI_PREFIX + tag() + "_" + trainingId;
  }

  function listIndexKey() as String {
    return KEY_LIST_INDEX_PREFIX + tag();
  }

  function planiIndexKey() as String {
    return KEY_PLANI_INDEX_PREFIX + tag();
  }

  function clearAllData() as Void {
    var tags = ApiConfig.allCacheTags();
    for (var i = 0; i < tags.size(); i++) {
      var t = tags[i];
      if (t instanceof String) {
        clearTag(t as String);
      }
    }
    clearLegacyKeys();
    ResumeStore.clear();
  }

  function clearTag(t as String) as Void {
    safeDel(KEY_PANEL_PREFIX + t);
    var listIds = getIdIndex(KEY_LIST_INDEX_PREFIX + t);
    for (var i = 0; i < listIds.size(); i++) {
      var wid = listIds[i];
      if (wid instanceof String) {
        safeDel(KEY_LIST_PREFIX + t + "_" + (wid as String));
      }
    }
    safeDel(KEY_LIST_INDEX_PREFIX + t);
    var planiIds = getIdIndex(KEY_PLANI_INDEX_PREFIX + t);
    for (var j = 0; j < planiIds.size(); j++) {
      var tid = planiIds[j];
      if (tid instanceof String) {
        safeDel(KEY_PLANI_PREFIX + t + "_" + (tid as String));
      }
    }
    safeDel(KEY_PLANI_INDEX_PREFIX + t);
  }

  function clearLegacyKeys() as Void {
    safeDel(KEY_LEGACY_PANEL);
    var listIds = getIdIndex(KEY_LEGACY_LIST_INDEX);
    for (var i = 0; i < listIds.size(); i++) {
      var wid = listIds[i];
      if (wid instanceof String) {
        safeDel(KEY_LIST_PREFIX + (wid as String));
      }
    }
    safeDel(KEY_LEGACY_LIST_INDEX);
    var planiIds = getIdIndex(KEY_LEGACY_PLANI_INDEX);
    for (var j = 0; j < planiIds.size(); j++) {
      var tid = planiIds[j];
      if (tid instanceof String) {
        safeDel(KEY_PLANI_PREFIX + (tid as String));
      }
    }
    safeDel(KEY_LEGACY_PLANI_INDEX);
  }

  function savePanel(data as Lang.Array) as Boolean {
    return safeSet(panelKey(), data);
  }

  function getPanel() as Lang.Array or Null {
    return getArray(panelKey());
  }

  function saveTrainings(workoutId as String, data as Lang.Array) as Boolean {
    if (workoutId.length() == 0) {
      return false;
    }
    var ok = safeSet(listKey(workoutId), data);
    if (ok) {
      addToIndex(listIndexKey(), workoutId);
    }
    return ok;
  }

  function getTrainings(workoutId as String) as Lang.Array or Null {
    if (workoutId.length() == 0) {
      return null;
    }
    return getArray(listKey(workoutId));
  }

  function savePlani(trainingId as String, data as Lang.Dictionary) as Boolean {
    if (trainingId.length() == 0) {
      return false;
    }
    var ok = safeSet(planiKey(trainingId), data);
    if (ok) {
      addToIndex(planiIndexKey(), trainingId);
    }
    return ok;
  }

  function getPlani(trainingId as String) as Lang.Dictionary or Null {
    if (trainingId.length() == 0) {
      return null;
    }
    try {
      var v = Storage.getValue(planiKey(trainingId));
      if (v != null && v instanceof Lang.Dictionary) {
        return v as Lang.Dictionary;
      }
    } catch (ex) {
    }
    return null;
  }

  function pruneTrainingsForWorkouts(workouts as Lang.Array) as Void {
    var valid = workoutIdSet(workouts);
    var ids = getIdIndex(listIndexKey());
    var kept = [] as Lang.Array;
    for (var i = 0; i < ids.size(); i++) {
      var raw = ids[i];
      if (!(raw instanceof String)) {
        continue;
      }
      var wid = raw as String;
      if (valid.get(wid) != null) {
        kept.add(wid);
      } else {
        safeDel(listKey(wid));
      }
    }
    safeSet(listIndexKey(), kept);
  }

  function prunePlaniForTrainings(trainings as Lang.Array) as Void {
    var valid = trainingIdSet(trainings);
    var ids = getIdIndex(planiIndexKey());
    var kept = [] as Lang.Array;
    for (var i = 0; i < ids.size(); i++) {
      var raw = ids[i];
      if (!(raw instanceof String)) {
        continue;
      }
      var tid = raw as String;
      if (valid.get(tid) != null) {
        kept.add(tid);
      } else {
        safeDel(planiKey(tid));
      }
    }
    safeSet(planiIndexKey(), kept);
  }

  function workoutIdSet(workouts as Lang.Array) as Lang.Dictionary {
    var out = {} as Lang.Dictionary;
    for (var i = 0; i < workouts.size(); i++) {
      var item = workouts[i];
      if (item instanceof Lang.Dictionary) {
        var id = AppState.workoutId(item as Lang.Dictionary);
        if (id.length() > 0) {
          out.put(id, true);
        }
      }
    }
    return out;
  }

  function trainingIdSet(trainings as Lang.Array) as Lang.Dictionary {
    var out = {} as Lang.Dictionary;
    for (var i = 0; i < trainings.size(); i++) {
      var item = trainings[i];
      if (item instanceof Lang.Dictionary) {
        var id = AppState.trainingId(item as Lang.Dictionary);
        if (id.length() > 0) {
          out.put(id, true);
        }
      }
    }
    return out;
  }

  function getIdIndex(key as String) as Lang.Array {
    var arr = getArray(key);
    if (arr != null) {
      return arr;
    }
    return [] as Lang.Array;
  }

  function addToIndex(indexKey as String, id as String) as Void {
    var ids = getIdIndex(indexKey);
    for (var i = 0; i < ids.size(); i++) {
      var existing = ids[i];
      if (existing instanceof String && (existing as String).equals(id)) {
        return;
      }
    }
    ids.add(id);
    safeSet(indexKey, ids);
  }

  function getArray(key as String) as Lang.Array or Null {
    try {
      var v = Storage.getValue(key);
      if (v != null && v instanceof Lang.Array) {
        return v as Lang.Array;
      }
    } catch (ex) {
    }
    return null;
  }

  function safeSet(key as String, value as Lang.Object) as Boolean {
    try {
      Storage.setValue(key, value);
      return true;
    } catch (ex) {
      return false;
    }
  }

  function safeDel(key as String) as Void {
    try {
      Storage.deleteValue(key);
    } catch (e) {
    }
  }
}
