import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../services/auth_service.dart';

final authProvider = AsyncNotifierProvider<AuthNotifier, SignedInUser?>(
  AuthNotifier.new,
);

class AuthNotifier extends AsyncNotifier<SignedInUser?> {
  @override
  Future<SignedInUser?> build() => AuthService.instance.signInSilently();

  Future<void> signIn() async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(AuthService.instance.signIn);
  }

  Future<void> signOut() async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(() async {
      await AuthService.instance.signOut();
      return null;
    });
  }
}
