import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Math;
import Toybox.WatchUi;

// Layout helpers for round displays (e.g. fenix 7s, 240×240).
module RoundUi {
  const EDGE_MARGIN = 14;
  const MENU_HINT_X = 10;

  function drawMenuHint(dc as Graphics.Dc) as Void {
    dc.setColor(Graphics.COLOR_DK_GRAY, Graphics.COLOR_TRANSPARENT);
    var cy = dc.getHeight() / 2;
    var x = MENU_HINT_X;
    dc.fillCircle(x, cy - 7, 2);
    dc.fillCircle(x, cy, 2);
    dc.fillCircle(x, cy + 7, 2);
  }

  // Garmin-style curved hint near the Start/action button (top-right).
  // Drawn manually so it is always a short segment, never a full border.
  function drawStartHint(dc as Graphics.Dc) as Void {
    var w = dc.getWidth();
    var h = dc.getHeight();
    dc.setColor(Graphics.COLOR_LT_GRAY, Graphics.COLOR_TRANSPARENT);
    if (w == h) {
      var cx = w / 2;
      var cy = h / 2;
      var r = radius(dc) + 4;
      // Bezel ticks 8.5..11.5 of 60, mapped to Garmin angles
      // (0 = 3 o'clock, 90 = 12 o'clock). Adjacent radii make it solid.
      drawArcSegment(dc, cx, cy, r, 21, 39);
      drawArcSegment(dc, cx, cy, r - 1, 21, 39);
      drawArcSegment(dc, cx, cy, r - 2, 21, 39);
    } else {
      // Rectangular screens: a short diagonal line in the top-right corner.
      dc.drawLine(w - 38, 8, w - 8, 20);
      dc.drawLine(w - 36, 10, w - 8, 21);
    }
  }

  function drawArcSegment(
    dc as Graphics.Dc,
    cx as Number,
    cy as Number,
    r as Number,
    startDeg as Number,
    endDeg as Number
  ) as Void {
    var prevX = 0;
    var prevY = 0;
    for (var d = startDeg; d <= endDeg; d += 3) {
      var rad = (d * 3.14159265) / 180.0;
      var x = cx + (r * Math.cos(rad)).toNumber();
      var y = cy - (r * Math.sin(rad)).toNumber();
      if (d > startDeg) {
        dc.drawLine(prevX, prevY, x, y);
      }
      prevX = x;
      prevY = y;
    }
  }

  function drawDownChevron(dc as Graphics.Dc, y as Number) as Void {
    var cx = centerX(dc);
    dc.setColor(Graphics.COLOR_LT_GRAY, Graphics.COLOR_TRANSPARENT);
    dc.drawLine(cx - 8, y, cx, y + 6);
    dc.drawLine(cx + 8, y, cx, y + 6);
  }

  function drawUpChevron(dc as Graphics.Dc, y as Number) as Void {
    var cx = centerX(dc);
    dc.setColor(Graphics.COLOR_LT_GRAY, Graphics.COLOR_TRANSPARENT);
    dc.drawLine(cx - 8, y + 6, cx, y);
    dc.drawLine(cx + 8, y + 6, cx, y);
  }

  function centerX(dc as Graphics.Dc) as Number {
    return dc.getWidth() / 2;
  }

  function centerY(dc as Graphics.Dc) as Number {
    return dc.getHeight() / 2;
  }

  function radius(dc as Graphics.Dc) as Number {
    var cy = centerY(dc);
    return cy - EDGE_MARGIN;
  }

  // Chord width of the circular screen at row Y (pixels).
  function maxWidthAtY(dc as Graphics.Dc, y as Number) as Number {
    var cy = centerY(dc);
    var r = radius(dc);
    var dy = y - cy;
    if (dy < 0) {
      dy = -dy;
    }
    if (dy >= r) {
      return 48;
    }
    var half = Math.sqrt(r * r - dy * dy).toNumber();
    var w = half * 2 - 20;
    if (w < 48) {
      w = 48;
    }
    return w;
  }

  (:typecheck(false))
  function wrapTextLines(
    dc as Graphics.Dc,
    text as String,
    font as Graphics.FontDefinition,
    maxWidth as Number,
    maxLines as Number
  ) as Lang.Array {
    if (text == null || text.length() == 0 || maxWidth <= 0 || maxLines <= 0) {
      return [] as Lang.Array;
    }
    var lineH = dc.getFontHeight(font);
    var result = Graphics.fitTextToArea(text, font, maxWidth, lineH * maxLines, false);
    if (result == null) {
      // Null means the text does not fit: truncate instead of drawing nothing.
      result = Graphics.fitTextToArea(text, font, maxWidth, lineH * maxLines, true);
    }
    if (result == null) {
      return [text] as Lang.Array;
    }
    return DetailTextLayout.splitParagraphs(result);
  }

  (:typecheck(false))
  function wrapToWidth(
    dc as Graphics.Dc,
    text as String,
    font as Graphics.FontDefinition,
    maxWidth as Number
  ) as Lang.Array {
    return wrapTextLines(dc, text, font, maxWidth, 6);
  }

  (:typecheck(false))
  function ellipsizeLine(
    dc as Graphics.Dc,
    text as String,
    font as Graphics.FontDefinition,
    maxWidth as Number
  ) as String {
    if (text.length() == 0) {
      return "";
    }
    var lineH = dc.getFontHeight(font);
    var result = Graphics.fitTextToArea(text, font, maxWidth, lineH, true);
    var lines = [] as Lang.Array;
    if (result instanceof Lang.Array) {
      lines = result as Lang.Array;
    } else if (result instanceof String) {
      lines = [result] as Lang.Array;
    }
    if (lines.size() == 0) {
      return text;
    }
    var line = lines[0];
    if (!(line instanceof String)) {
      return text;
    }
    var lineStr = line as String;
    if (lines.size() > 1 && lineStr.length() < text.length()) {
      if (lineStr.length() > 1) {
        return lineStr.substring(0, lineStr.length() - 1) + "...";
      }
    }
    return lineStr;
  }

  function drawCenteredLine(
    dc as Graphics.Dc,
    y as Number,
    text as String,
    font as Graphics.FontDefinition,
    color as Number
  ) as Void {
    if (text.length() == 0) {
      return;
    }
    dc.setColor(color, Graphics.COLOR_TRANSPARENT);
    var maxW = maxWidthAtY(dc, y);
    var line = ellipsizeLine(dc, text, font, maxW);
    dc.drawText(centerX(dc), y, font, line, Graphics.TEXT_JUSTIFY_CENTER);
  }

  function drawSelectionBar(
    dc as Graphics.Dc,
    x as Number,
    y as Number,
    rowH as Number,
    color as Number
  ) as Void {
    dc.setColor(color, Graphics.COLOR_TRANSPARENT);
    var barH = rowH - 8;
    if (barH < 8) {
      barH = 8;
    }
    dc.fillRectangle(x, y - barH / 2, 3, barH);
  }

  function drawStatusBanner(dc as Graphics.Dc, text as String or Null, warning as Boolean) as Void {
    if (text == null || text.length() == 0) {
      return;
    }
    var y = dc.getHeight() - 18;
    var color = warning ? Graphics.COLOR_ORANGE : Graphics.COLOR_LT_GRAY;
    dc.setColor(color, Graphics.COLOR_TRANSPARENT);
    var maxW = maxWidthAtY(dc, y);
    var line = ellipsizeLine(dc, text, Graphics.FONT_XTINY, maxW);
    dc.drawText(centerX(dc), y, Graphics.FONT_XTINY, line, Graphics.TEXT_JUSTIFY_CENTER);
  }

  // One line of text. Text wider than the clip is left-aligned and shifted by
  // the marquee offset; shorter text uses the requested alignment.
  function drawMarqueeLine(
    dc as Graphics.Dc,
    x as Number,
    top as Number,
    clipW as Number,
    text as String,
    font as Graphics.FontDefinition,
    centered as Boolean,
    marqueeOffset as Number
  ) as Void {
    if (centered && dc.getTextWidthInPixels(text, font) <= clipW) {
      dc.drawText(x + clipW / 2, top, font, text, Graphics.TEXT_JUSTIFY_CENTER);
      return;
    }
    dc.setClip(x, top, clipW, dc.getFontHeight(font) + 2);
    dc.drawText(x + marqueeOffset, top, font, text, Graphics.TEXT_JUSTIFY_LEFT);
    dc.clearClip();
  }

  function drawClippedText(
    dc as Graphics.Dc,
    x as Number,
    y as Number,
    clipW as Number,
    rowH as Number,
    text as String,
    font as Graphics.FontDefinition,
    color as Number,
    xOffset as Number
  ) as Void {
    if (text.length() == 0 || clipW <= 0) {
      return;
    }
    dc.setColor(color, Graphics.COLOR_TRANSPARENT);
    var top = y - rowH / 2;
    if (top < 0) {
      top = 0;
    }
    dc.setClip(x, top, clipW, rowH);
    dc.drawText(
      x + xOffset,
      y,
      font,
      text,
      Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER
    );
    dc.clearClip();
  }

  function textWidth(dc as Graphics.Dc, text as String, font as Graphics.FontDefinition) as Number {
    if (text.length() == 0) {
      return 0;
    }
    return dc.getTextWidthInPixels(text, font);
  }
}
