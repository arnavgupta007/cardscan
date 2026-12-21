import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../services/local_db.dart';

final savedCardsProvider =
    AsyncNotifierProvider<SavedCardsNotifier, List<SavedCard>>(
      SavedCardsNotifier.new,
    );

class SavedCardsNotifier extends AsyncNotifier<List<SavedCard>> {
  @override
  Future<List<SavedCard>> build() => LocalDb.instance.getAll();
  Future<void> reload() async =>
      state = await AsyncValue.guard(LocalDb.instance.getAll);
  Future<bool> delete(SavedCard saved) async {
    final queued = await LocalDb.instance.deleteSaved(saved);
    await reload();
    return queued;
  }
}
