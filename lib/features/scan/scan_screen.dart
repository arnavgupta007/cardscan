import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:permission_handler/permission_handler.dart';

import '../../services/image_service.dart';
import 'ocr_loading_screen.dart';
import 'scan_providers.dart';

class ScanScreen extends ConsumerStatefulWidget {
  const ScanScreen({super.key});

  @override
  ConsumerState<ScanScreen> createState() => _ScanScreenState();
}

class _ScanScreenState extends ConsumerState<ScanScreen> {
  final ImageService _imageService = ImageService();

  XFile? _previewFile;
  bool _addingBackSide = false;
  bool _isPicking = false;

  Future<void> _takePhoto() async {
    await _pickImage(_imageService.takePhoto);
  }

  Future<void> _chooseFromGallery() async {
    await _pickImage(_imageService.chooseFromGallery);
  }

  Future<void> _pickImage(Future<ImagePickResult> Function() pick) async {
    if (_isPicking) return;

    setState(() => _isPicking = true);
    final result = await pick();
    if (!mounted) return;
    setState(() => _isPicking = false);

    if (result.file != null) {
      setState(() => _previewFile = result.file);
      return;
    }

    switch (result.issue) {
      case ImagePickIssue.permissionDenied:
        _showMessage(
          'Camera permission was denied. You can allow it and try again.',
        );
        break;
      case ImagePickIssue.permissionPermanentlyDenied:
        _showSettingsMessage();
        break;
      case ImagePickIssue.failed:
        _showMessage('The image could not be opened. Please try again.');
        break;
      case null:
        _showMessage(
          'No photo selected. You can try again whenever you’re ready.',
        );
        break;
    }
  }

  void _usePhoto() {
    final file = _previewFile;
    if (file == null) return;

    ref.read(capturedImageProvider.notifier).add(file.path);
    setState(() => _previewFile = null);
  }

  void _retake() {
    setState(() => _previewFile = null);
  }

  void _addBackSide() {
    setState(() => _addingBackSide = true);
  }

  void _finish() {
    ref.invalidate(ocrResultProvider);
    Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => const OcrLoadingScreen()));
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _showSettingsMessage() async {
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Camera permission is off'),
        content: const Text(
          'CardScan needs camera access to take a card photo. Open Android Settings and allow Camera, or choose a photo from your gallery.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Not now'),
          ),
          FilledButton(
            onPressed: () async {
              Navigator.pop(dialogContext);
              await openAppSettings();
            },
            child: const Text('Open Settings'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final imagePaths = ref.watch(capturedImageProvider);
    final hasFrontImage = imagePaths.isNotEmpty;
    final hasBackImage = imagePaths.length > 1;
    final Widget content;

    if (_previewFile != null) {
      content = _buildPreview();
    } else if (_addingBackSide && !hasBackImage) {
      content = _buildPickerOptions();
    } else if (hasFrontImage) {
      content = _buildSavedImages(imagePaths, hasBackImage);
    } else {
      content = _buildPickerOptions();
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Scan Card')),
      body: SafeArea(
        child: Padding(padding: const EdgeInsets.all(24), child: content),
      ),
    );
  }

  Widget _buildPickerOptions() {
    final sideLabel = _addingBackSide ? 'Back side' : 'Front side';

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 440),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Icon(
              Icons.credit_card_outlined,
              size: 64,
              color: Theme.of(context).colorScheme.primary,
            ),
            const SizedBox(height: 20),
            Text(
              'Capture the $sideLabel',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: 10),
            Text(
              'Place the card on a plain surface, fill the frame, avoid shadows.',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyLarge,
            ),
            const SizedBox(height: 28),
            FilledButton.icon(
              onPressed: _isPicking ? null : _takePhoto,
              icon: const Icon(Icons.camera_alt_outlined),
              label: const Text('Take Photo'),
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: _isPicking ? null : _chooseFromGallery,
              icon: const Icon(Icons.photo_library_outlined),
              label: const Text('Choose from Gallery'),
            ),
            if (_isPicking) ...[
              const SizedBox(height: 20),
              const Center(child: CircularProgressIndicator()),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildPreview() {
    final sideLabel = _addingBackSide ? 'Back side' : 'Front side';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(sideLabel, style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 16),
        Expanded(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: Image.file(
              File(_previewFile!.path),
              fit: BoxFit.contain,
              errorBuilder: (context, error, stackTrace) => const Center(
                child: Text(
                  'This image can’t be previewed. Please choose another.',
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 20),
        OutlinedButton.icon(
          onPressed: _retake,
          icon: const Icon(Icons.refresh),
          label: const Text('Retake'),
        ),
        const SizedBox(height: 10),
        FilledButton.icon(
          onPressed: _usePhoto,
          icon: const Icon(Icons.check),
          label: const Text('Use this photo'),
        ),
      ],
    );
  }

  Widget _buildSavedImages(List<String> imagePaths, bool hasBackImage) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 440),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              hasBackImage ? 'Both sides are ready' : 'Front side is ready',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: 20),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _imageThumbnail(imagePaths[0], 'Front'),
                if (hasBackImage) ...[
                  const SizedBox(width: 16),
                  _imageThumbnail(imagePaths[1], 'Back'),
                ],
              ],
            ),
            const SizedBox(height: 28),
            if (!hasBackImage)
              OutlinedButton.icon(
                onPressed: _addBackSide,
                icon: const Icon(Icons.add_a_photo_outlined),
                label: const Text('Add back side'),
              ),
            if (!hasBackImage) const SizedBox(height: 10),
            FilledButton(onPressed: _finish, child: const Text('Extract text')),
          ],
        ),
      ),
    );
  }

  Widget _imageThumbnail(String path, String label) {
    return Column(
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: Image.file(
            File(path),
            width: 132,
            height: 156,
            fit: BoxFit.cover,
            errorBuilder: (context, error, stackTrace) => Container(
              width: 132,
              height: 156,
              color: Theme.of(context).colorScheme.surfaceContainerHighest,
              alignment: Alignment.center,
              child: const Icon(Icons.broken_image_outlined),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Text(label),
      ],
    );
  }
}
