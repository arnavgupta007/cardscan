import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../services/ocr_service.dart';
import '../settings/preprocessing_provider.dart';

/// Up to two selected image paths: front first, then optional back.
final capturedImageProvider =
    NotifierProvider<CapturedImagesNotifier, List<String>>(
      CapturedImagesNotifier.new,
    );

class CapturedImagesNotifier extends Notifier<List<String>> {
  @override
  List<String> build() => const [];

  void add(String path) {
    if (state.length >= 2) return;
    state = [...state, path];
  }

  void clear() => state = const [];
}

/// Processes the currently selected front and optional back images.
final ocrResultProvider = AsyncNotifierProvider<OcrResultNotifier, OcrResult>(
  OcrResultNotifier.new,
);

class OcrResultNotifier extends AsyncNotifier<OcrResult> {
  final OcrService _ocrService = OcrService();

  @override
  Future<OcrResult> build() async {
    final imagePaths = ref.watch(capturedImageProvider);
    final preprocess = await ref.watch(ocrPreprocessingProvider.future);
    return _ocrService.extractTextFromImages(
      imagePaths,
      preprocess: preprocess,
    );
  }
}
