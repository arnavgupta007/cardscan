import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../services/card_parser.dart';
import '../review/review_screen.dart';
import 'scan_providers.dart';

class OcrLoadingScreen extends ConsumerStatefulWidget {
  const OcrLoadingScreen({super.key});

  @override
  ConsumerState<OcrLoadingScreen> createState() => _OcrLoadingScreenState();
}

class _OcrLoadingScreenState extends ConsumerState<OcrLoadingScreen> {
  bool _openingReview = false;

  @override
  Widget build(BuildContext context) {
    final result = ref.watch(ocrResultProvider);
    result.whenOrNull(
      data: (ocr) {
        if (!_openingReview) {
          _openingReview = true;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (!mounted) return;
            final paths = ref.read(capturedImageProvider);
            Navigator.of(context).pushReplacement(
              MaterialPageRoute<void>(
                builder: (_) => ReviewScreen(
                  parsedCard: CardParser().parse(ocr),
                  ocrResult: ocr,
                  imagePaths: paths,
                ),
              ),
            );
          });
        }
      },
    );

    return Scaffold(
      appBar: AppBar(title: const Text('Reading the card…')),
      body: Center(
        child: result.when(
          loading: () => const Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircularProgressIndicator(),
              SizedBox(height: 20),
              Text('Reading the card…'),
            ],
          ),
          error: (error, stack) => Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('We couldn’t read this image. Please try again.'),
                const SizedBox(height: 12),
                FilledButton(
                  onPressed: () {
                    _openingReview = false;
                    ref.invalidate(ocrResultProvider);
                  },
                  child: const Text('Try again'),
                ),
              ],
            ),
          ),
          data: (_) => const CircularProgressIndicator(),
        ),
      ),
    );
  }
}
