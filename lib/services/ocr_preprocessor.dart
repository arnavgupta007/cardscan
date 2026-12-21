import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;
import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';

/// Makes a disposable OCR copy; UI previews and saved photos stay original.
class OcrPreprocessor {
  Future<String> createProcessedCopy(String originalPath) async {
    final input = await File(originalPath).readAsBytes();
    final bytes = await compute(
      _preprocessBytes,
      input,
      debugLabel: 'CardScan OCR image preprocessing',
    );
    final temp = await getTemporaryDirectory();
    final output = File(
      path.join(temp.path, 'cardscan_ocr_${const Uuid().v4()}.jpg'),
    );
    await output.writeAsBytes(bytes, flush: true);
    return output.path;
  }
}

Uint8List _preprocessBytes(Uint8List bytes) {
  final decoded = img.decodeImage(bytes);
  if (decoded == null)
    throw const FormatException('Unsupported or damaged image');
  var oriented = img.bakeOrientation(decoded);
  const maxDimension = 2400;
  final longest = math.max(oriented.width, oriented.height);
  if (longest > maxDimension) {
    oriented = img.copyResize(
      oriented,
      width: (oriented.width * maxDimension / longest).round(),
      height: (oriented.height * maxDimension / longest).round(),
      interpolation: img.Interpolation.average,
    );
  }
  final grey = img.grayscale(oriented);
  final adjusted = img.adjustColor(grey, contrast: 1.12, saturation: 0);
  return Uint8List.fromList(img.encodeJpg(adjusted, quality: 92));
}
