import 'package:card_scan/main.dart';
import 'package:card_scan/features/auth/auth_provider.dart';
import 'package:card_scan/services/auth_service.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('home screen shows the scan action', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [authProvider.overrideWith(FakeAuthNotifier.new)],
        child: const CardScanApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('CardScan'), findsOneWidget);
    expect(find.text('Scan Card'), findsOneWidget);
  });
}

class FakeAuthNotifier extends AuthNotifier {
  @override
  Future<SignedInUser?> build() async => const SignedInUser(
    name: 'Test User',
    email: 'test@example.com',
    photoUrl: null,
  );
}
