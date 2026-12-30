import Toybox.Application.Storage;
import Toybox.Lang;
import Toybox.Time;

// Remembers the open training, so a launch shortly after the app was closed on
// it (by the system, a crash or the user) returns there. Going back from the
// training forgets it.
module ResumeStore {
  const KEY = "resume_training";
  const MAX_AGE_SEC = 7200;

  function save() as Void {
    if (AppState.selectedWorkout == null || AppState.selectedTraining == null) {
      return;
    }
    CacheStore.safeSet(KEY, {
      "workout" => AppState.workoutId(AppState.selectedWorkout),
      "training" => AppState.trainingId(AppState.selectedTraining),
      "week" => AppState.dictString(AppState.selectedTraining, "semana"),
      "day" => AppState.dictString(AppState.selectedTraining, "dia"),
      "scroll" => AppState.scrollOffset,
      "at" => Time.now().value()
    } as Lang.Dictionary);
  }

  function clear() as Void {
    CacheStore.safeDel(KEY);
  }

  // The saved position, or null when there is none or it is too old.
  function load() as Lang.Dictionary or Null {
    try {
      var v = Storage.getValue(KEY);
      if (v instanceof Lang.Dictionary) {
        var d = v as Lang.Dictionary;
        var at = HttpSupport.numberField(d, "at");
        if (at != null) {
          var age = Time.now().value() - at;
          if (age >= 0 && age <= MAX_AGE_SEC) {
            return d;
          }
        }
      }
    } catch (ex) {
    }
    return null;
  }
}
