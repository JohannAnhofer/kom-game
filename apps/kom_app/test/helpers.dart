import 'package:flutter_test/flutter_test.dart';
import 'package:kom_app/app_settings.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus_platform_interface/share_plus_platform_interface.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Einstellungen im Speicher statt auf dem Gerät.
Future<AppSettings> testSettings([Map<String, Object> values = const {}]) {
  SharedPreferences.setMockInitialValues(values);
  return AppSettings.load();
}

/// Merkt sich, was geteilt wird, statt das Menü des Geräts zu öffnen.
class FakeShare extends SharePlatform {
  final List<ShareParams> shared = [];
  bool fails = false;

  @override
  Future<ShareResult> share(ShareParams params) async {
    if (fails) throw Exception('geht nicht');
    shared.add(params);
    return const ShareResult('', ShareResultStatus.success);
  }
}

/// Tippt auf [button] und wartet, bis das PDF fertig ist.
Future<void> tapShare(WidgetTester tester, String button) async {
  final finder = find.widgetWithText(OutlinedButton, button);
  await tester.tap(finder);
  await tester.pump();
  bool busy() => tester.widget<OutlinedButton>(finder).onPressed == null;
  expect(busy(), isTrue);
  for (var i = 0; i < 500 && busy(); i++) {
    // Bilder und Schriften lädt nur die echte Uhr.
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 10)),
    );
    await tester.pump();
  }
  expect(busy(), isFalse);
}

/// Tippt auf den Pfeil oben links. `tester.pageBack` sucht ihn nach seinem
/// englischen Namen.
Future<void> goBack(WidgetTester tester) => tester.tap(find.byType(BackButton));
