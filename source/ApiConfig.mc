import Toybox.Application.Properties;
import Toybox.Lang;
import Toybox.WatchUi;

module ApiConfig {
  const MODE_AUTO = 0;
  const MODE_TRAINING = 1;
  const MODE_ENTRENAMIENTO = 2;
  const MODE_MOBILE = 3;

  const KEY_MODE = "api_mode";

  function mode() as Number {
    try {
      var v = Properties.getValue(KEY_MODE);
      if (v instanceof String) {
        var s = (v as String).toLower();
        if (s.equals("training") || s.equals("nueva") || s.equals("1")) {
          return MODE_TRAINING;
        }
        if (s.equals("entrenamiento") || s.equals("vieja") || s.equals("2")) {
          return MODE_ENTRENAMIENTO;
        }
        if (s.equals("mobile") || s.equals("movil") || s.equals("3")) {
          return MODE_MOBILE;
        }
      } else if (v instanceof Number) {
        var n = v as Number;
        if (n == MODE_TRAINING || n == MODE_ENTRENAMIENTO || n == MODE_MOBILE) {
          return n;
        }
      }
    } catch (ex) {
    }
    return MODE_AUTO;
  }

  function setMode(value as Number) as Void {
    try {
      Properties.setValue(KEY_MODE, value);
    } catch (ex) {
    }
  }

  function keyForMode(value as Number) as String {
    if (value == MODE_TRAINING) {
      return "training";
    }
    if (value == MODE_ENTRENAMIENTO) {
      return "entrenamiento";
    }
    if (value == MODE_MOBILE) {
      return "mobile";
    }
    return "auto";
  }

  function modeLabel(value as Number) as String {
    if (value == MODE_TRAINING) {
      return L10n.t(Rez.Strings.ApiModeTraining);
    }
    if (value == MODE_ENTRENAMIENTO) {
      return L10n.t(Rez.Strings.ApiModeEntrenamiento);
    }
    if (value == MODE_MOBILE) {
      return L10n.t(Rez.Strings.ApiModeMobile);
    }
    return L10n.t(Rez.Strings.ApiModeAuto);
  }

  function nextMode(value as Number) as Number {
    if (value == MODE_AUTO) {
      return MODE_TRAINING;
    }
    if (value == MODE_TRAINING) {
      return MODE_ENTRENAMIENTO;
    }
    if (value == MODE_ENTRENAMIENTO) {
      return MODE_MOBILE;
    }
    return MODE_AUTO;
  }

  // Cache namespaces keep the normalized data from each API generation apart.
  function cacheTag() as String {
    return cacheTagForMode(mode());
  }

  function cacheTagForMode(value as Number) as String {
    if (value == MODE_TRAINING) {
      return "training";
    }
    if (value == MODE_ENTRENAMIENTO) {
      return "entrenamiento";
    }
    if (value == MODE_MOBILE) {
      return "mobile";
    }
    return "auto";
  }

  function allCacheTags() as Lang.Array {
    return ["auto", "training", "entrenamiento", "mobile"] as Lang.Array;
  }

  function usesV2(value as Number) as Boolean {
    return value != MODE_MOBILE;
  }

  // Normalizes a subdomain from user input. Accepts full URLs and
  // "<subdomain>.turnosweb.com" as well as a plain subdomain.
  function normalizeDomain(input as String) as String {
    var s = HtmlUtil.trim(input).toLower();
    if (s.length() == 0) {
      return "";
    }
    var scheme = s.find("://");
    if (scheme != null) {
      s = s.substring((scheme as Number) + 3, s.length());
    }
    var slash = s.find("/");
    if (slash != null) {
      s = s.substring(0, slash as Number);
    }
    var dot = s.find(".turnosweb.com");
    if (dot != null) {
      s = s.substring(0, dot as Number);
    }
    var at = s.find("@");
    if (at != null) {
      s = s.substring((at as Number) + 1, s.length());
    }
    return HtmlUtil.trim(s);
  }

  function baseUrl(domain as String) as String {
    return "https://" + domain + ".turnosweb.com";
  }
}
