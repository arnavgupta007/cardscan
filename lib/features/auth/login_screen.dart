import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'auth_provider.dart';

class LoginScreen extends ConsumerWidget {
  const LoginScreen({super.key, required this.onContinueWithoutSignIn});

  final VoidCallback onContinueWithoutSignIn;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.listen(authProvider, (previous, next) {
      if (next.asData?.value != null &&
          context.mounted &&
          (ModalRoute.of(context)?.isCurrent ?? false) &&
          Navigator.of(context).canPop()) {
        Navigator.of(context).pop();
      }
    });
    final auth = ref.watch(authProvider);
    final error = auth.hasError ? auth.error.toString() : null;
    final loading = auth.isLoading;

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(28),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.badge_outlined,
                    size: 76,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                  const SizedBox(height: 20),
                  Text(
                    'Welcome to CardScan',
                    style: Theme.of(context).textTheme.headlineSmall,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 10),
                  const Text(
                    'Sign in to continue. You can also scan and save cards on this device without signing in.',
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 24),
                  if (error != null) ...[
                    Text(
                      error,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 16),
                  ],
                  FilledButton.icon(
                    onPressed: loading
                        ? null
                        : () => ref.read(authProvider.notifier).signIn(),
                    icon: loading
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.login),
                    label: const Text('Sign in with Google'),
                  ),
                  const SizedBox(height: 12),
                  TextButton(
                    onPressed: loading ? null : onContinueWithoutSignIn,
                    child: const Text('Continue without signing in'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
