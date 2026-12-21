import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

final ocrPreprocessingProvider =
    AsyncNotifierProvider<OcrPreprocessingNotifier, bool>(
      OcrPreprocessingNotifier.new,
    );

class OcrPreprocessingNotifier extends AsyncNotifier<bool> {
  static const _key = 'cardscan_ocr_preprocessing_enabled';
  final SharedPreferencesAsync _preferences = SharedPreferencesAsync();
  @override
  Future<bool> build() async => await _preferences.getBool(_key) ?? true;
  Future<void> setEnabled(bool value) async {
    await _preferences.setBool(_key, value);
    state = AsyncData(value);
  }
}
