import 'package:kom_app/app_settings.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Einstellungen im Speicher statt auf dem Gerät.
Future<AppSettings> testSettings([Map<String, Object> values = const {}]) {
  SharedPreferences.setMockInitialValues(values);
  return AppSettings.load();
}
