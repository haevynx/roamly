import 'dart:io';

import 'package:integration_test/integration_test_driver_extended.dart';

Future<void> main() async {
  const outDir =
      '/Users/aurora/.gemini/antigravity/brain/c0ba2b40-b1fc-4c4f-b617-8c53ca0a6a60/scratch/audit';
  await Directory(outDir).create(recursive: true);

  await integrationDriver(
    onScreenshot: (String name, List<int> bytes, [Map<String, Object?>? args]) async {
      final file = File('$outDir/$name.png');
      await file.writeAsBytes(bytes);
      return true;
    },
  );
}
