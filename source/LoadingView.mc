import Toybox.Graphics;
import Toybox.Lang;
import Toybox.WatchUi;

class LoadingView extends WatchUi.View {

  function initialize() {
    View.initialize();
  }

  function onUpdate(dc as Graphics.Dc) as Void {
    dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_BLACK);
    dc.clear();
    RoundUi.drawCenteredLine(
      dc,
      RoundUi.centerY(dc),
      L10n.t(Rez.Strings.LoadingLabel),
      Graphics.FONT_SMALL,
      Graphics.COLOR_LT_GRAY
    );
    RoundUi.drawStatusBanner(dc, UiState.banner, UiState.bannerWarning);
  }
}
