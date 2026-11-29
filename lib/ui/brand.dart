import 'package:material_ui/material_ui.dart';

import 'text_style.dart';

/// The vnxMATRIX brand book: the colours of the network's own screens.
abstract final class BrandColors {
  /// The page: near black with a green cast.
  static const voidBlack = Color(0xFF020504);

  /// Cards and buttons on the page.
  static const surface = Color(0xFF07120F);

  /// The wordmark's MATRIX and the brand green.
  static const matrix = Color(0xFF34E39C);

  /// Accents: what is on, selected or measured.
  static const neon = Color(0xFF1DE9B6);

  /// The wordmark's vnx.
  static const steel = Color(0xFFA9B4C4);

  /// Unprotected, a warning.
  static const ember = Color(0xFFF0A35E);

  /// Text on the page.
  static const text = Color(0xFFF4FBF8);

  /// Quieter text on the page.
  static const muted = Color(0xFF8FAB9F);

  /// Icons and quiet labels on dark controls.
  static const mist = Color(0xFFCFE3DA);

  /// Text on a neon fill.
  static const onNeon = Color(0xFF03241C);

  /// The wordmark on a light page.
  static const steelOnLight = Color(0xFF4A5566);
  static const matrixOnLight = Color(0xFF0F9F68);
}

/// The brand's text: Manrope, medium for running text, extra bold for the
/// wordmark and headlines.
extension BrandTextStyle on TextStyle {
  TextStyle get toBrand => copyWith(fontFamily: FontFamily.manrope.value);

  TextStyle get toBrandMedium => copyWith(
    fontFamily: FontFamily.manrope.value,
    fontWeight: FontWeight.w500,
  );

  TextStyle get toBrandBold => copyWith(
    fontFamily: FontFamily.manrope.value,
    fontWeight: FontWeight.w700,
  );

  TextStyle get toBrandHeavy => copyWith(
    fontFamily: FontFamily.manrope.value,
    fontWeight: FontWeight.w800,
  );
}

/// "vnx" in steel and "MATRIX" in green, the way the brand book sets it.
class BrandWordmark extends StatelessWidget {
  const BrandWordmark({
    super.key,
    required this.style,
    this.name = 'vnxMATRIX',
  });

  /// Size and line height of the wordmark; weights and colours are its own.
  final TextStyle style;

  /// The full name, split after its lowercase prefix.
  final String name;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final split = name.indexOf(RegExp('[A-Z]'));
    final prefix = split <= 0 ? '' : name.substring(0, split);
    final rest = split <= 0 ? name : name.substring(split);
    return Text.rich(
      TextSpan(
        children: [
          TextSpan(
            text: prefix,
            style: style.toBrandMedium.copyWith(
              color: dark ? BrandColors.steel : BrandColors.steelOnLight,
            ),
          ),
          TextSpan(
            text: rest,
            style: style.toBrandHeavy.copyWith(
              color: dark ? BrandColors.matrix : BrandColors.matrixOnLight,
            ),
          ),
        ],
      ),
      maxLines: 1,
      semanticsLabel: name,
    );
  }
}
