import 'dart:io';

import 'package:kom_app/lan/web_bundle.dart';

/// Baut die Web-Version für Mitspieler ohne App und legt sie als Asset ab.
/// Vor jedem Bauen für Android, iOS und Apple TV ausführen:
///
///     dart run tool/build_browser_guest.dart
Future<void> main() async {
  final target = File('assets/browser/guest.bundle');
  // Sonst steckte die alte Fassung in der neuen.
  if (target.existsSync()) target.deleteSync();

  const output = 'build/browser_guest';
  final build = await Process.start(
    'flutter',
    [
      'build',
      'web',
      '--release',
      '--no-web-resources-cdn',
      '--no-wasm-dry-run',
      '--dart-define=KOM_BROWSER_GUEST=true',
      '--output=$output',
    ],
    mode: ProcessStartMode.inheritStdio,
    runInShell: Platform.isWindows,
  );
  final result = await build.exitCode;
  if (result != 0) exit(result);

  final root = Directory(output);
  final files = <String, List<int>>{};
  final gzip = GZipCodec(level: 9);
  final all = root.listSync(recursive: true).whereType<File>().toList()
    ..sort((a, b) => a.path.compareTo(b.path));
  for (final file in all) {
    final path = file.path
        .substring(root.path.length + 1)
        .replaceAll(Platform.pathSeparator, '/');
    if (!_needed(path)) continue;
    files[path] = gzip.encode(file.readAsBytesSync());
  }
  for (final path in [
    'index.html',
    'main.dart.js',
    'canvaskit/canvaskit.wasm',
    'canvaskit/chromium/canvaskit.wasm',
  ]) {
    if (!files.containsKey(path)) {
      stderr.writeln('$path fehlt im Build, die Ablage hat sich geändert.');
      exit(1);
    }
  }
  target.writeAsBytesSync(WebBundle.pack(files));
  final size = (target.lengthSync() / 1e6).toStringAsFixed(1);
  stdout.writeln('${target.path}: ${files.length} Dateien, $size MB');
}

/// Lässt weg, was ein Browser für diese Version nie anfragt.
bool _needed(String path) {
  if (path.startsWith('.') || path.endsWith('.symbols')) return false;
  if (path.endsWith('.map')) return false;
  if (path.startsWith('assets/assets/browser/')) return false;
  if (path.startsWith('canvaskit/')) {
    return path.startsWith('canvaskit/canvaskit.') ||
        path.startsWith('canvaskit/chromium/');
  }
  return true;
}
