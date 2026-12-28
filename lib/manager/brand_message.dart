import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/ui/icons/icons.dart';
import 'package:fl_clash/ui/ui.dart';
import 'package:material_ui/material_ui.dart';

/// vnxMATRIX: how a notice of each level looks on the brand's card. Every
/// level has its glyph, so a plain notice also reads as the app's own.
Glyph brandMessageGlyph(MessageLevel level) => switch (level) {
  MessageLevel.info => AppGlyphs.info,
  MessageLevel.success => AppGlyphs.checkCircle,
  MessageLevel.warning => AppGlyphs.warning,
  MessageLevel.error => AppGlyphs.error,
};

Color brandMessageColor(BrandAlertLook look, MessageLevel level) =>
    switch (level) {
      MessageLevel.info || MessageLevel.success => look.accent,
      MessageLevel.warning => look.warning,
      MessageLevel.error => look.error,
    };

/// The hairline: the card's own, or the colour of a warning or an error.
Color brandMessageEdge(BrandAlertLook look, MessageLevel level) =>
    switch (level) {
      MessageLevel.info || MessageLevel.success => look.edge,
      MessageLevel.warning || MessageLevel.error => brandMessageColor(
        look,
        level,
      ).withValues(alpha: 0.5),
    };
