import 'dart:io';
import 'dart:typed_data';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

Future<void> saveAndShareBytes({
  required Uint8List bytes,
  required String filename,
  required String mimeType,
  String? subject,
  String? text,
}) async {
  final base = await getTemporaryDirectory();
  final dir = Directory(p.join(base.path, 'dhan_exports'));
  if (!await dir.exists()) {
    await dir.create(recursive: true);
  }
  final file = File(p.join(dir.path, filename));
  await file.writeAsBytes(bytes, flush: true);
  await SharePlus.instance.share(
    ShareParams(
      files: [XFile(file.path, mimeType: mimeType)],
      subject: subject,
      text: text,
    ),
  );
}
