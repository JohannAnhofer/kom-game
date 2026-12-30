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

  test('der Name ist auf jeder Plattform derselbe', () {
    for (final (file, texts) in [
      (
        'android/app/src/main/AndroidManifest.xml',
        ['android:label="$appName"'],
      ),
      (
        'ios/Runner/Info.plist',
        ['<string>$appName</string>', '<string>$appName verbindet sich'],
      ),
      (
        'tvos/Runner/Info.plist',
        ['<string>$appName</string>', '<string>$appName verbindet sich'],
      ),
      (
        'web/index.html',
        [
          'apple-mobile-web-app-title" content="$appName"',
          '<title>$appName</title>',
          '>$appName wird geladen<',
          "'Loading $appName'",
        ],
      ),
      for (final folder in const ['ios', 'tvos']) ...[
        (
          '$folder/Runner/de.lproj/InfoPlist.strings',
          ['"$appName verbindet sich'],
        ),
        ('$folder/Runner/en.lproj/InfoPlist.strings', ['"$appName connects']),
      ],
      ('web/manifest.json', ['"name": "$appName"', '"short_name": "$appName"']),
    ]) {
      final content = File(file).readAsStringSync();
      for (final text in texts) {
        expect(content, contains(text), reason: file);
      }
    }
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
