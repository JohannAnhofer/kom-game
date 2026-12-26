import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kom_app/app_version.dart';
import 'package:kom_app/main.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers.dart';

void main() {
  test('die angezeigte Version ist die aus der pubspec.yaml', () {
    expect(
      File('pubspec.yaml').readAsLinesSync(),
      contains('version: $appVersion+$appBuild'),
    );
  });

  testWidgets('auf dem Handy hochkant ohne Scrollen zu sehen', (tester) async {
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    for (final size in const [Size(320, 568), Size(402, 874)]) {
      tester.view.physicalSize = size;
      await tester.pumpWidget(KomApp(settings: await testSettings()));
      await tester.pump();
      final version = find.text('Version $appVersion ($appBuild)');
      expect(tester.getRect(version).bottom, lessThan(size.height));
      expect(tester.takeException(), isNull);
    }
  });
}
