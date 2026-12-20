import 'package:material_ui/material_ui.dart';

import 'screens/setup_screen.dart';

void main() {
  runApp(const KomApp());
}

class KomApp extends StatelessWidget {
  const KomApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'KoM',
      theme: ThemeData(colorSchemeSeed: const Color(0xFF2E7D32)),
      home: const SetupScreen(),
    );
  }
}
