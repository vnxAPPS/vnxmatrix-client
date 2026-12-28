import 'package:material_ui/material_ui.dart';

import 'brand.dart';
import 'shape.dart';
import 'surface.dart';
import 'text_style.dart';
import 'typography.dart';

/// Turns on the vnxMATRIX look for the alerts and notices under it: an
/// opaque card with a hairline, as the home's sheets have, Manrope, and a
/// neon default action, in place of upstream's glass. The app sets it above
/// its navigator; without it the alerts keep upstream's look.
class BrandSurfaces extends InheritedWidget {
  const BrandSurfaces({super.key, this.enabled = true, required super.child});

  final bool enabled;

  static bool of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<BrandSurfaces>()?.enabled ??
      false;

  @override
  bool updateShouldNotify(BrandSurfaces oldWidget) =>
      enabled != oldWidget.enabled;
}

/// The colours of a branded alert or notice: on a dark page the brand
/// book's own, on a light one the theme's with a deeper green, as on the
/// home.
class BrandAlertLook {
  BrandAlertLook(BuildContext context)
    : _theme = Theme.of(context),
      dark = Theme.of(context).brightness == Brightness.dark;

  final ThemeData _theme;
  final bool dark;

  ColorScheme get _colorScheme => _theme.colorScheme;

  /// The card itself.
  Color get surface =>
      dark ? BrandColors.surface : SurfaceLevel.card.colorOf(_colorScheme);

  /// The hairline around the card.
  Color get edge => dark
      ? BrandColors.neon.withValues(alpha: 0.22)
      : _colorScheme.outlineVariant.withValues(alpha: 0.7);

  /// The fill of the buttons that are not the default one.
  Color get plainFill => dark
      ? BrandColors.text.withValues(alpha: 0.07)
      : SurfaceLevel.page.colorOf(_colorScheme);

  Color get accent => dark ? BrandColors.neon : BrandColors.matrixOnLight;

  Color get onAccent => dark ? BrandColors.onNeon : Colors.white;

  Color get text => dark ? BrandColors.text : _colorScheme.onSurface;

  Color get muted => dark ? BrandColors.muted : _colorScheme.onSurfaceVariant;

  Color get warning => dark ? BrandColors.ember : const Color(0xFFC46A1C);

  Color get error => _colorScheme.error;

  /// Deeper than upstream's, so the opaque card stands off the page.
  Color get scrim => Colors.black.withValues(alpha: dark ? 0.62 : 0.32);

  ShapeBorder shape({double corner = 28, Color? edge}) =>
      RoundedSuperellipseBorder(
        borderRadius: AppRadius.all(corner),
        side: BorderSide(color: edge ?? this.edge),
      );

  /// The theme inside the card: the default action takes the accent, and
  /// everything is set in Manrope.
  ThemeData get theme => _theme
      .copyWith(
        colorScheme: _colorScheme.copyWith(
          primary: accent,
          onPrimary: onAccent,
        ),
      )
      .withFontFamily(FontFamily.manrope.value);
}
