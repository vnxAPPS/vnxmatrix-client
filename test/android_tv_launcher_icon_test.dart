import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';

String _androidAttribute(String source, String element, String attribute) {
  final elementTag = RegExp('<$element\\b[^>]*>').firstMatch(source)!.group(0)!;
  return RegExp(
    'android:$attribute="([^"]+)"',
  ).firstMatch(elementTag)!.group(1)!;
}

double _androidDoubleAttribute(
  String source,
  String element,
  String attribute,
) {
  return double.parse(_androidAttribute(source, element, attribute));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('TV launcher icons meet density-specific minimum sizes', () async {
    const expectedSizes = {
      'mdpi': 80,
      'hdpi': 120,
      'xhdpi': 160,
      'xxhdpi': 240,
      'xxxhdpi': 320,
    };

    for (final MapEntry(key: density, value: size) in expectedSizes.entries) {
      final file = File(
        'android/app/src/main/res/'
        'mipmap-television-$density/ic_launcher.webp',
      );
      expect(file.existsSync(), isTrue, reason: 'missing ${file.path}');

      final codec = await ui.instantiateImageCodec(await file.readAsBytes());
      final frame = await codec.getNextFrame();
      expect(
        (frame.image.width, frame.image.height),
        (size, size),
        reason: file.path,
      );
      frame.image.dispose();
      codec.dispose();
    }
  });

  test('TV adaptive launcher icon stays centered in the safe zone', () {
    final adaptiveIcon = File(
      'android/app/src/main/res/'
      'mipmap-television-anydpi-v26/ic_launcher.xml',
    ).readAsStringSync();
    expect(
      _androidAttribute(adaptiveIcon, 'foreground', 'drawable'),
      '@drawable/ic_launcher_foreground_tv',
    );
    expect(
      _androidAttribute(adaptiveIcon, 'background', 'drawable'),
      '@color/ic_launcher_background',
    );

    final vector = File(
      'android/app/src/main/res/drawable/'
      'ic_launcher_foreground_tv.xml',
    ).readAsStringSync();
    final viewportWidth = _androidDoubleAttribute(
      vector,
      'vector',
      'viewportWidth',
    );
    final viewportHeight = _androidDoubleAttribute(
      vector,
      'vector',
      'viewportHeight',
    );
    // vnxMATRIX: the network's triangle as one stroked path, no transforms.
    expect(vector, isNot(contains('<group')));
    final points = [
      for (final match in RegExp(
        r'(-?\d+(?:\.\d+)?),(-?\d+(?:\.\d+)?)',
      ).allMatches(_androidAttribute(vector, 'path', 'pathData')))
        ui.Offset(double.parse(match[1]!), double.parse(match[2]!)),
    ];
    expect(points, hasLength(3));
    final stroke = _androidDoubleAttribute(vector, 'path', 'strokeWidth') / 2;

    ui.Offset toDp(ui.Offset point) => ui.Offset(
      point.dx / viewportWidth * 108,
      point.dy / viewportHeight * 108,
    );
    final xs = points.map((point) => point.dx);
    final ys = points.map((point) => point.dy);
    final bounds = ui.Rect.fromPoints(
      toDp(
        ui.Offset(xs.reduce(math.min) - stroke, ys.reduce(math.min) - stroke),
      ),
      toDp(
        ui.Offset(xs.reduce(math.max) + stroke, ys.reduce(math.max) + stroke),
      ),
    );
    final centroid = toDp(
      points.reduce((a, b) => a + b) / points.length.toDouble(),
    );
    const safeZone = ui.Rect.fromLTWH(18, 18, 72, 72);

    expect(bounds.left, greaterThanOrEqualTo(safeZone.left));
    expect(bounds.top, greaterThanOrEqualTo(safeZone.top));
    expect(bounds.right, lessThanOrEqualTo(safeZone.right));
    expect(bounds.bottom, lessThanOrEqualTo(safeZone.bottom));
    expect(bounds.center.dx, closeTo(safeZone.center.dx, 0.05));
    // A triangle looks centred between the middle of its box and its
    // centroid: the box alone would make it look high, the centroid low.
    expect(bounds.center.dy, lessThanOrEqualTo(safeZone.center.dy));
    expect(centroid.dy, greaterThanOrEqualTo(safeZone.center.dy));
  });
}
