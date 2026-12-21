import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'features/history/history_screen.dart';
import 'features/auth/auth_provider.dart';
import 'features/auth/login_screen.dart';
import 'features/scan/scan_providers.dart';
import 'features/scan/scan_screen.dart';
import 'features/sync/sync_providers.dart';
import 'features/settings/settings_screen.dart';

void main() {
  runApp(const ProviderScope(child: CardScanApp()));
}

class CardScanApp extends StatelessWidget {
  const CardScanApp({super.key});

  @override
  Widget build(BuildContext context) {
    const seedColor = Color(0xFF176B5B);

    return MaterialApp(
      title: 'CardScan',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(seedColor: seedColor),
        scaffoldBackgroundColor: const Color(0xFFF7F8F7),
        appBarTheme: const AppBarTheme(centerTitle: false),
        filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
          ),
        ),
      ),
      home: const AuthEntry(),
    );
  }
}

class AuthEntry extends ConsumerWidget {
  const AuthEntry({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(pendingSyncCoordinatorProvider);
    final auth = ref.watch(authProvider);
    return auth.when(
      loading: () =>
          const Scaffold(body: Center(child: CircularProgressIndicator())),
      error: (error, stack) => LoginScreen(
        onContinueWithoutSignIn: () => Navigator.of(context).pushReplacement(
          MaterialPageRoute<void>(builder: (_) => const HomeScreen()),
        ),
      ),
      data: (user) => user == null
          ? LoginScreen(
              onContinueWithoutSignIn: () =>
                  Navigator.of(context).pushReplacement(
                    MaterialPageRoute<void>(builder: (_) => const HomeScreen()),
                  ),
            )
          : const HomeScreen(),
    );
  }
}

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(pendingSyncCoordinatorProvider);
    final auth = ref.watch(authProvider);
    final user = auth.asData?.value;
    return Scaffold(
      appBar: AppBar(
        title: const Text('CardScan'),
        actions: [
          IconButton(
            tooltip: 'Settings',
            icon: const Icon(Icons.settings_outlined),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const SettingsScreen()),
            ),
          ),
        ],
      ),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (user != null) ...[
                CircleAvatar(
                  radius: 30,
                  backgroundImage: user.photoUrl == null
                      ? null
                      : NetworkImage(user.photoUrl!),
                  child: user.photoUrl == null
                      ? const Icon(Icons.person_outline, size: 30)
                      : null,
                ),
                const SizedBox(height: 8),
                Text(user.name, style: Theme.of(context).textTheme.titleMedium),
                Text(user.email, style: Theme.of(context).textTheme.bodySmall),
                TextButton.icon(
                  onPressed: auth.isLoading
                      ? null
                      : () => ref.read(authProvider.notifier).signOut(),
                  icon: const Icon(Icons.logout),
                  label: const Text('Sign out'),
                ),
                const SizedBox(height: 12),
              ] else ...[
                OutlinedButton.icon(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => LoginScreen(
                        onContinueWithoutSignIn: () =>
                            Navigator.of(context).pop(),
                      ),
                    ),
                  ),
                  icon: const Icon(Icons.login),
                  label: const Text('Sign in with Google'),
                ),
                const SizedBox(height: 12),
              ],
              Icon(
                Icons.badge_outlined,
                size: 72,
                color: Theme.of(context).colorScheme.primary,
              ),
              const SizedBox(height: 20),
              Text(
                'Keep every connection close',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: 10),
              Text(
                'Scan a business card to get started.',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyLarge,
              ),
              const SizedBox(height: 28),
              FilledButton.icon(
                onPressed: () {
                  ref.read(capturedImageProvider.notifier).clear();
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(builder: (_) => const ScanScreen()),
                  );
                },
                icon: const Icon(Icons.document_scanner_outlined),
                label: const Text('Scan Card'),
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const HistoryScreen(),
                  ),
                ),
                icon: const Icon(Icons.folder_open_outlined),
                label: const Text('Saved cards'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
