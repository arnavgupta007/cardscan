import 'dart:async';
import 'dart:ui' show PlatformDispatcher;
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'features/history/history_screen.dart';
import 'features/auth/auth_provider.dart';
import 'features/auth/login_screen.dart';
import 'features/scan/scan_providers.dart';
import 'features/scan/scan_screen.dart';
import 'features/sync/sync_providers.dart';
import 'features/settings/settings_screen.dart';
import 'features/privacy/consent_gate.dart';

final GlobalKey<ScaffoldMessengerState> appMessengerKey =
    GlobalKey<ScaffoldMessengerState>();

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  FlutterError.onError = (details) {
    if (kDebugMode) FlutterError.presentError(details);
    _reportError(details.exception, details.stack);
  };
  PlatformDispatcher.instance.onError = (error, stack) {
    _reportError(error, stack);
    return true;
  };
  runZonedGuarded(
    () => runApp(const ProviderScope(child: CardScanApp())),
    (error, stack) => _reportError(error, stack),
  );
}

void _reportError(Object error, StackTrace? stack) {
  if (kDebugMode) debugPrint('CardScan error: $error\n$stack');
  appMessengerKey.currentState
    ?..hideCurrentSnackBar()
    ..showSnackBar(
      const SnackBar(content: Text('Something went wrong. Please try again.')),
    );
}

class CardScanApp extends StatelessWidget {
  const CardScanApp({super.key});

  @override
  Widget build(BuildContext context) {
    const seedColor = Color(0xFF176B5B);

    return MaterialApp(
      scaffoldMessengerKey: appMessengerKey,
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
      home: const ConsentGate(child: AuthEntry()),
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
    final colors = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 20,
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.badge_outlined, size: 34, color: colors.primary),
            const SizedBox(width: 13),
            Container(width: 1.5, height: 38, color: colors.outlineVariant),
            const SizedBox(width: 15),
            RichText(
              text: TextSpan(
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  fontSize: 26,
                  letterSpacing: -.7,
                  fontWeight: FontWeight.w500,
                ),
                children: [
                  TextSpan(
                    text: 'Card',
                    style: TextStyle(color: colors.onSurface),
                  ),
                  TextSpan(
                    text: 'Scan',
                    style: TextStyle(
                      color: colors.primary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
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
      body: Stack(
        children: [
          const Positioned.fill(
            child: CustomPaint(painter: _DashboardBackgroundPainter()),
          ),
          SafeArea(
            child: LayoutBuilder(
              builder: (context, constraints) => SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(24, 20, 24, 28),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 460),
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        minHeight: constraints.maxHeight - 48,
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          _AccountHeader(
                            name: user?.name,
                            email: user?.email,
                            photoUrl: user?.photoUrl,
                            signedIn: user != null,
                            busy: auth.isLoading,
                            onSignOut: () =>
                                ref.read(authProvider.notifier).signOut(),
                            onSignIn: () => Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) => LoginScreen(
                                  onContinueWithoutSignIn: () =>
                                      Navigator.of(context).pop(),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 14),
                          const SizedBox(
                            height: 190,
                            width: double.infinity,
                            child: CustomPaint(
                              painter: _CardScanIllustrationPainter(),
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Keep every connection close',
                            textAlign: TextAlign.center,
                            style: Theme.of(context).textTheme.headlineSmall
                                ?.copyWith(
                                  fontSize: 25,
                                  fontWeight: FontWeight.w600,
                                  letterSpacing: -.65,
                                ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Scan a business card to get started.',
                            textAlign: TextAlign.center,
                            style: Theme.of(context).textTheme.bodyLarge
                                ?.copyWith(color: colors.onSurfaceVariant),
                          ),
                          const SizedBox(height: 22),
                          SizedBox(
                            width: 230,
                            child: FilledButton.icon(
                              onPressed: () {
                                ref
                                    .read(capturedImageProvider.notifier)
                                    .clear();
                                Navigator.of(context).push(
                                  MaterialPageRoute<void>(
                                    builder: (_) => const ScanScreen(),
                                  ),
                                );
                              },
                              icon: const Icon(Icons.document_scanner_outlined),
                              label: const Text('Scan Card'),
                            ),
                          ),
                          const SizedBox(height: 12),
                          SizedBox(
                            width: 230,
                            child: OutlinedButton.icon(
                              onPressed: () => Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (_) => const HistoryScreen(),
                                ),
                              ),
                              icon: const Icon(Icons.folder_open_outlined),
                              label: const Text('Saved cards'),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: colors.primary,
                                side: BorderSide(color: colors.outlineVariant),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _AccountHeader extends StatelessWidget {
  const _AccountHeader({
    required this.name,
    required this.email,
    required this.photoUrl,
    required this.signedIn,
    required this.busy,
    required this.onSignOut,
    required this.onSignIn,
  });

  final String? name;
  final String? email;
  final String? photoUrl;
  final bool signedIn;
  final bool busy;
  final VoidCallback onSignOut;
  final VoidCallback onSignIn;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final displayName = name?.trim().isNotEmpty == true
        ? name!.trim()
        : 'Welcome to CardScan';
    final initial = displayName.trim().isEmpty
        ? 'C'
        : displayName.trim()[0].toUpperCase();
    return Column(
      children: [
        Container(
          padding: const EdgeInsets.all(7),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: colors.primaryContainer.withValues(alpha: .62),
          ),
          child: CircleAvatar(
            radius: 37,
            backgroundColor: const Color(0xFFF07800),
            foregroundColor: Colors.white,
            backgroundImage: photoUrl == null || photoUrl!.isEmpty
                ? null
                : NetworkImage(photoUrl!),
            onBackgroundImageError: photoUrl == null || photoUrl!.isEmpty
                ? null
                : (_, _) {},
            child: photoUrl == null || photoUrl!.isEmpty
                ? Text(
                    initial,
                    style: const TextStyle(
                      fontSize: 34,
                      fontWeight: FontWeight.w500,
                    ),
                  )
                : null,
          ),
        ),
        const SizedBox(height: 12),
        Text(
          displayName,
          textAlign: TextAlign.center,
          style: Theme.of(
            context,
          ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600),
        ),
        if (email?.trim().isNotEmpty == true) ...[
          const SizedBox(height: 3),
          Text(
            email!,
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(
              context,
            ).textTheme.bodySmall?.copyWith(color: colors.onSurfaceVariant),
          ),
        ] else if (!signedIn) ...[
          const SizedBox(height: 3),
          Text(
            'Your cards stay on this device unless you sign in.',
            textAlign: TextAlign.center,
            style: Theme.of(
              context,
            ).textTheme.bodySmall?.copyWith(color: colors.onSurfaceVariant),
          ),
        ],
        const SizedBox(height: 4),
        if (signedIn)
          FilledButton.tonalIcon(
            onPressed: busy ? null : onSignOut,
            icon: const Icon(Icons.logout, size: 18),
            label: const Text('Sign out'),
            style: TextButton.styleFrom(
              foregroundColor: colors.primary,
              backgroundColor: colors.primaryContainer.withValues(alpha: .55),
              padding: const EdgeInsets.symmetric(horizontal: 21, vertical: 9),
              visualDensity: VisualDensity.compact,
              shape: const StadiumBorder(),
            ),
          )
        else
          TextButton.icon(
            onPressed: onSignIn,
            icon: const Icon(Icons.login, size: 18),
            label: const Text('Sign in with Google'),
            style: TextButton.styleFrom(
              foregroundColor: colors.primary,
              visualDensity: VisualDensity.compact,
            ),
          ),
      ],
    );
  }
}

class _DashboardBackgroundPainter extends CustomPainter {
  const _DashboardBackgroundPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final mint = Paint()
      ..color = const Color(0xFFE7F2EE).withValues(alpha: .75);
    final pale = Paint()..color = const Color(0xFFF0F7F4).withValues(alpha: .8);
    final top = Path()
      ..moveTo(0, 0)
      ..lineTo(size.width * .43, 0)
      ..cubicTo(
        size.width * .32,
        size.height * .13,
        size.width * .12,
        size.height * .21,
        0,
        size.height * .29,
      )
      ..close();
    canvas.drawPath(top, pale);
    final bottom = Path()
      ..moveTo(size.width, size.height * .78)
      ..lineTo(size.width, size.height)
      ..lineTo(size.width * .45, size.height)
      ..cubicTo(
        size.width * .62,
        size.height * .94,
        size.width * .76,
        size.height * .83,
        size.width,
        size.height * .78,
      )
      ..close();
    canvas.drawPath(bottom, mint);
    final inner = Path()
      ..moveTo(size.width, size.height * .88)
      ..lineTo(size.width, size.height)
      ..lineTo(size.width * .69, size.height)
      ..cubicTo(
        size.width * .82,
        size.height * .95,
        size.width * .9,
        size.height * .91,
        size.width,
        size.height * .88,
      )
      ..close();
    canvas.drawPath(
      inner,
      Paint()..color = const Color(0xFFD7EBE4).withValues(alpha: .82),
    );
  }

  @override
  bool shouldRepaint(covariant _DashboardBackgroundPainter oldDelegate) =>
      false;
}

class _CardScanIllustrationPainter extends CustomPainter {
  const _CardScanIllustrationPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final mint = const Color(0xFFE9F3F0);
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(size.width * .49, size.height * .68),
        width: size.width * .81,
        height: size.height * .68,
      ),
      Paint()..color = mint.withValues(alpha: .72),
    );
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(size.width * .53, size.height * .72),
        width: size.width * .92,
        height: size.height * .09,
      ),
      Paint()..color = mint.withValues(alpha: .6),
    );
    final card = Rect.fromCenter(
      center: Offset(size.width * .5, size.height * .52),
      width: size.width * .52,
      height: size.height * .58,
    );
    final shadow = Paint()
      ..color = const Color(0xFFB9D8CD).withValues(alpha: .42)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 11);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        card.shift(const Offset(0, 8)),
        const Radius.circular(18),
      ),
      shadow,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(card, const Radius.circular(18)),
      Paint()..color = const Color(0xFFFCFEFD),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(card, const Radius.circular(18)),
      Paint()
        ..color = const Color(0xFFB8D9CE)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3,
    );
    final dark = Paint()
      ..color = const Color(0xFF08745D)
      ..strokeWidth = 6
      ..strokeCap = StrokeCap.round;
    final light = Paint()
      ..color = const Color(0xFF72BBA8)
      ..strokeWidth = 6
      ..strokeCap = StrokeCap.round;
    final left = card.left - 10,
        right = card.right + 10,
        top = card.top - 8,
        bottom = card.bottom + 8;
    for (final p in [
      (Offset(left, top + 25), Offset(left, top), dark),
      (Offset(left, top), Offset(left + 25, top), dark),
      (Offset(right - 25, top), Offset(right, top), dark),
      (Offset(right, top), Offset(right, top + 25), dark),
      (Offset(left, bottom - 25), Offset(left, bottom), light),
      (Offset(left, bottom), Offset(left + 25, bottom), light),
      (Offset(right - 25, bottom), Offset(right, bottom), light),
      (Offset(right, bottom - 25), Offset(right, bottom), light),
    ]) {
      canvas.drawLine(p.$1, p.$2, p.$3);
    }
    final avatarCenter = Offset(
      card.left + card.width * .24,
      card.top + card.height * .43,
    );
    canvas.drawCircle(
      avatarCenter.translate(0, -9),
      13,
      Paint()..color = const Color(0xFF60B09D),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: avatarCenter.translate(0, 18),
          width: 36,
          height: 24,
        ),
        const Radius.circular(12),
      ),
      Paint()..color = const Color(0xFF60B09D),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(
          card.left + card.width * .47,
          card.top + card.height * .3,
          card.width * .36,
          11,
        ),
        const Radius.circular(6),
      ),
      Paint()..color = const Color(0xFF74BBA9),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(
          card.left + card.width * .47,
          card.top + card.height * .49,
          card.width * .32,
          9,
        ),
        const Radius.circular(5),
      ),
      Paint()..color = const Color(0xFFA6D1C5),
    );
    final spark = Paint()
      ..color = const Color(0xFF62B5A1)
      ..strokeWidth = 5
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(
      Offset(card.right + 35, card.top - 25),
      Offset(card.right + 38, card.top - 43),
      spark,
    );
    canvas.drawLine(
      Offset(card.right + 50, card.top - 15),
      Offset(card.right + 64, card.top - 30),
      spark,
    );
    canvas.drawLine(
      Offset(card.right + 57, card.top + 2),
      Offset(card.right + 76, card.top - 3),
      spark,
    );
  }

  @override
  bool shouldRepaint(covariant _CardScanIllustrationPainter oldDelegate) =>
      false;
}
