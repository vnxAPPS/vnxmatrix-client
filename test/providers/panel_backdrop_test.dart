import 'dart:ui' as ui;

import 'package:fl_clash/providers/state.dart';
import 'package:flutter_test/flutter_test.dart';

class _Display extends Fake implements ui.Display {
  _Display(this.size);

  @override
  final ui.Size size;
}

void main() {
  test('the backdrop is decoded for the longest side of any screen', () {
    expect(
      longestScreenSide([
        _Display(const ui.Size(1920, 1080)),
        _Display(const ui.Size(1440, 2560.5)),
      ]),
      2561,
    );
  });

  test('the backdrop keeps its size while no screen is reported', () {
    expect(longestScreenSide(const []), isNull);
    expect(longestScreenSide([_Display(ui.Size.zero)]), isNull);
  });
}
