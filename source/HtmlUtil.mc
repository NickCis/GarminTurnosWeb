import Toybox.Lang;
import Toybox.StringUtil;

module HtmlUtil {
  function cleanHtml(html as String) as String {
    if (html == null || html.length() == 0) {
      return "";
    }
    var s = stripHtmlToText(html);
    s = decodeEntities(s);
    s = stripInvisible(s);
    s = asciiFallback(s);
    return normalizeLines(s);
  }

  // Some symbols are not in the watch fonts and render as '?'. Keep the
  // meaning with ASCII equivalents.
  function asciiFallback(s as String) as String {
    var out = s;
    out = replaceAll(out, "→", "->");
    out = replaceAll(out, "…", "...");
    out = replaceAll(out, "·", "-");
    out = replaceAll(out, "•", "-");
    out = replaceAll(out, "′", "'");
    out = replaceAll(out, "–", "-");
    out = replaceAll(out, "—", "-");
    return out;
  }

  function stripHtmlToText(s as String) as String {
    var out = "";
    var pos = 0;
    var n = s.length();
    while (pos < n) {
      var rel = s.substring(pos, n).find("<");
      if (rel == null) {
        out += s.substring(pos, n);
        break;
      }
      var tagStart = pos + (rel as Number);
      if (tagStart > pos) {
        out += s.substring(pos, tagStart);
      }
      if (tagStart + 3 < n && s.substring(tagStart, tagStart + 4).equals("<!--")) {
        var commentEnd = findFrom(s, "-->", tagStart + 4);
        if (commentEnd == null) {
          break;
        }
        pos = (commentEnd as Number) + 3;
        continue;
      }

      var tagEnd = findFrom(s, ">", tagStart + 1);
      if (tagEnd == null) {
        break;
      }
      var tag = s.substring(tagStart, (tagEnd as Number) + 1);
      if (isLineBreakTag(tag)) {
        out += "\n";
      }
      pos = (tagEnd as Number) + 1;
    }
    return out;
  }

  function isLineBreakTag(tag as String) as Boolean {
    if (tag.length() < 3) {
      return false;
    }
    return tag.equals("<br>") ||
      tag.equals("<br/>") ||
      tag.equals("<br />") ||
      tag.equals("<BR>") ||
      tag.equals("<BR/>") ||
      tag.equals("<BR />") ||
      tag.equals("</p>") ||
      tag.equals("</P>") ||
      tag.equals("</div>") ||
      tag.equals("</DIV>") ||
      tag.equals("</li>") ||
      tag.equals("</LI>");
  }

  function findFrom(s as String, needle as String, start as Number) as Number or Null {
    if (start >= s.length()) {
      return null;
    }
    var rel = s.substring(start, s.length()).find(needle);
    if (rel == null) {
      return null;
    }
    return start + (rel as Number);
  }

  function decodeEntities(s as String) as String {
    var out = s;
    // Named entities only (no &#NNN; / &#xHH;). Decode &amp; first so
    // double-encoded forms like &amp;aacute; still resolve.
    out = replaceAll(out, "&amp;", "&");
    out = replaceAll(out, "&nbsp;", " ");
    out = replaceAll(out, "&lt;", "<");
    out = replaceAll(out, "&gt;", ">");
    out = replaceAll(out, "&quot;", "\"");
    out = replaceAll(out, "&apos;", "'");
    out = replaceAll(out, "&acute;", "´");
    out = replaceAll(out, "&grave;", "`");
    out = replaceAll(out, "&circ;", "^");
    out = replaceAll(out, "&tilde;", "~");
    out = replaceAll(out, "&cedil;", "¸");
    out = replaceAll(out, "&uml;", "¨");
    out = replaceAll(out, "&aacute;", "á");
    out = replaceAll(out, "&Aacute;", "Á");
    out = replaceAll(out, "&eacute;", "é");
    out = replaceAll(out, "&Eacute;", "É");
    out = replaceAll(out, "&iacute;", "í");
    out = replaceAll(out, "&Iacute;", "Í");
    out = replaceAll(out, "&oacute;", "ó");
    out = replaceAll(out, "&Oacute;", "Ó");
    out = replaceAll(out, "&uacute;", "ú");
    out = replaceAll(out, "&Uacute;", "Ú");
    out = replaceAll(out, "&ntilde;", "ñ");
    out = replaceAll(out, "&Ntilde;", "Ñ");
    out = replaceAll(out, "&uuml;", "ü");
    out = replaceAll(out, "&Uuml;", "Ü");
    out = replaceAll(out, "&auml;", "ä");
    out = replaceAll(out, "&Auml;", "Ä");
    out = replaceAll(out, "&ouml;", "ö");
    out = replaceAll(out, "&Ouml;", "Ö");
    out = replaceAll(out, "&ccedil;", "ç");
    out = replaceAll(out, "&Ccedil;", "Ç");
    out = replaceAll(out, "&iquest;", "¿");
    out = replaceAll(out, "&iexcl;", "¡");
    out = replaceAll(out, "&ordm;", "º");
    out = replaceAll(out, "&ordf;", "ª");
    out = replaceAll(out, "&deg;", "°");
    out = replaceAll(out, "&times;", "x");
    out = replaceAll(out, "&divide;", "/");
    out = replaceAll(out, "&plusmn;", "+/-");
    out = replaceAll(out, "&middot;", "-");
    out = replaceAll(out, "&bull;", "-");
    out = replaceAll(out, "&hellip;", "...");
    out = replaceAll(out, "&ndash;", "-");
    out = replaceAll(out, "&mdash;", "-");
    out = replaceAll(out, "&laquo;", "\"");
    out = replaceAll(out, "&raquo;", "\"");
    out = replaceAll(out, "&euro;", "EUR");
    out = replaceAll(out, "&copy;", "(c)");
    out = replaceAll(out, "&reg;", "(r)");
    out = replaceAll(out, "&trade;", "(tm)");
    out = replaceAll(out, "&shy;", "");
    return out;
  }

  // Zero-width / BOM / soft-hyphen junk from Word/CMS. Strip entity forms
  // (we don't decode numeric entities in general) and the raw Unicode chars.
  function stripInvisible(s as String) as String {
    var out = s;
    out = replaceAll(out, "&#65279;", "");
    out = replaceAll(out, "&#xFEFF;", "");
    out = replaceAll(out, "&#xfeff;", "");
    out = replaceAll(out, "&#8203;", "");
    out = replaceAll(out, "&#x200B;", "");
    out = replaceAll(out, "&#x200b;", "");
    out = replaceAll(out, "&#8204;", "");
    out = replaceAll(out, "&#x200C;", "");
    out = replaceAll(out, "&#x200c;", "");
    out = replaceAll(out, "&#8205;", "");
    out = replaceAll(out, "&#x200D;", "");
    out = replaceAll(out, "&#x200d;", "");
    out = replaceAll(out, "&#8288;", "");
    out = replaceAll(out, "&#x2060;", "");
    out = replaceAll(out, "&#173;", "");
    out = replaceAll(out, "&#xAD;", "");
    out = replaceAll(out, "&#xad;", "");
    out = replaceAll(out, utf8Char([0xEF, 0xBB, 0xBF] as Array<Number>), ""); // U+FEFF
    out = replaceAll(out, utf8Char([0xE2, 0x80, 0x8B] as Array<Number>), ""); // U+200B
    out = replaceAll(out, utf8Char([0xE2, 0x80, 0x8C] as Array<Number>), ""); // U+200C
    out = replaceAll(out, utf8Char([0xE2, 0x80, 0x8D] as Array<Number>), ""); // U+200D
    out = replaceAll(out, utf8Char([0xE2, 0x81, 0xA0] as Array<Number>), ""); // U+2060
    out = replaceAll(out, utf8Char([0xC2, 0xAD] as Array<Number>), ""); // U+00AD
    return out;
  }

  function utf8Char(bytes as Array<Number>) as String {
    return StringUtil.utf8ArrayToString(bytes);
  }

  function normalizeLines(s as String) as String {
    var out = "";
    var start = 0;
    var n = s.length();
    while (start <= n) {
      var end = nextLineEnd(s, start);
      var line = trim(s.substring(start, end));
      if (line.length() == 0) {
        if (end >= n) {
          break;
        }
        start = end + 1;
        continue;
      } else if (!line.equals("-")) {
        if (line.substring(0, 1).equals("-")) {
          line = trim(line.substring(1, line.length()));
        }
        if (line.length() > 0) {
          if (out.length() > 0) {
            out += "\n";
          }
          out += line;
        }
      }
      if (end >= n) {
        break;
      }
      start = end + 1;
    }
    return out;
  }

  function nextLineEnd(s as String, start as Number) as Number {
    var n = s.length();
    for (var i = start; i < n; i++) {
      var ch = s.substring(i, i + 1);
      if (ch.equals("\n") || ch.equals("\r")) {
        return i;
      }
    }
    return n;
  }

  function trim(s as String) as String {
    var start = 0;
    var end = s.length();
    while (start < end) {
      var c = s.substring(start, start + 1);
      if (c.equals(" ") || c.equals("\t")) {
        start += 1;
      } else {
        break;
      }
    }
    while (end > start) {
      var c2 = s.substring(end - 1, end);
      if (c2.equals(" ") || c2.equals("\t")) {
        end -= 1;
      } else {
        break;
      }
    }
    if (start >= end) {
      return "";
    }
    return s.substring(start, end);
  }

  function replaceAll(s as String, find as String, repl as String) as String {
    var idx = s.find(find);
    while (idx != null) {
      var i = idx as Number;
      s = s.substring(0, i) + repl + s.substring(i + find.length(), s.length());
      var nextStart = i + repl.length();
      if (nextStart >= s.length()) {
        break;
      }
      var rest = s.substring(nextStart, s.length());
      var nextIdx = rest.find(find);
      if (nextIdx == null) {
        break;
      }
      idx = nextStart + (nextIdx as Number);
    }
    return s;
  }
}
