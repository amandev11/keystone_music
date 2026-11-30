import 'package:aurora_music/sources/yt/po_token.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Default iOS builds do not enable PO token requests', () {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);

    expect(PoTokenService.available, isFalse);
  });
}
