import 'package:card_scan/main.dart';
import 'package:card_scan/features/auth/auth_provider.dart';
import 'package:card_scan/services/auth_service.dart';
import 'package:card_scan/features/privacy/consent_gate.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

void main() {
  testWidgets('consent gate blocks entry until I understand is tapped', (
    tester,
  ) async {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    await tester.pumpWidget(
      const MaterialApp(home: ConsentGate(child: Text('App ready'))),
    );
    await tester.pumpAndSettle();
    expect(find.text('App ready'), findsNothing);
    await tester.drag(find.byType(ListView), const Offset(0, -700));
    await tester.pumpAndSettle();
    expect(find.text('I understand'), findsOneWidget);
    await tester.tap(find.text('I understand'));
    await tester.pumpAndSettle();
    expect(find.text('App ready'), findsOneWidget);
  });

  testWidgets('home screen shows the scan action', (tester) async {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.withData({
          'cardscan_privacy_consent_v1': true,
        });
    await tester.pumpWidget(
      ProviderScope(
        overrides: [authProvider.overrideWith(FakeAuthNotifier.new)],
        child: const CardScanApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.byWidgetPredicate(
        (widget) =>
            widget is RichText && widget.text.toPlainText() == 'CardScan',
      ),
      findsOneWidget,
    );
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
