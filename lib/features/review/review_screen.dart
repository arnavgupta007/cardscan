import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../features/history/history_providers.dart';
import '../../features/auth/auth_provider.dart';
import '../../models/business_card.dart';
import '../../services/card_parser.dart';
import '../../services/local_db.dart';
import '../../services/ocr_service.dart';
import '../../services/sheets_service.dart';
import '../../services/sheets_logic.dart';
import '../../features/sync/sync_providers.dart';
import '../../features/categories/category_providers.dart';
import '../../models/card_category.dart';
import '../../services/category_logic.dart';
import 'review_validation.dart';

class ReviewScreen extends ConsumerStatefulWidget {
  const ReviewScreen({
    super.key,
    required this.parsedCard,
    required this.ocrResult,
    required this.imagePaths,
  });

  final ParsedCard parsedCard;
  final OcrResult ocrResult;
  final List<String> imagePaths;

  @override
  ConsumerState<ReviewScreen> createState() => _ReviewScreenState();
}

class _ReviewScreenState extends ConsumerState<ReviewScreen> {
  final _formKey = GlobalKey<FormState>();
  final Map<String, TextEditingController> _controllers = {};
  final Map<String, FocusNode> _focusNodes = {};
  final Set<String> _editedFields = {};
  String? _focusedField;
  bool _saving = false;
  bool _allowPop = false;
  String _selectedCategoryId = CardCategory.generalId;
  static const _categoryColors = [0xff0b765f, 0xff3157a4, 0xffa45b20, 0xff7556a8, 0xffbf466b];

  Future<void> _createCategory() async {
    final nameController = TextEditingController();
    var color = _categoryColors[0];
    String? error;
    final categories = ref.read(categoriesProvider).asData?.value ?? const <CardCategory>[];
    final created = await showDialog<CardCategory>(context: context, builder: (dialogContext) => StatefulBuilder(
      builder: (context, setDialogState) => AlertDialog(
        title: const Text('New category'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: nameController, maxLength: 40, decoration: InputDecoration(labelText: 'Name', errorText: error)),
          const SizedBox(height: 12),
          Wrap(spacing: 8, children: [for (final value in _categoryColors) InkWell(
            onTap: () => setDialogState(() => color = value),
            child: CircleAvatar(radius: 17, backgroundColor: Color(value), child: color == value ? const Icon(Icons.check, color: Colors.white, size: 18) : null),
          )]),
        ]),
        actions: [TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('Cancel')),
          FilledButton(onPressed: () async {
            final message = CategoryLogic.validateName(nameController.text, categories);
            if (message != null) { setDialogState(() => error = message); return; }
            final result = await ref.read(categoriesProvider.notifier).add(nameController.text, color);
            if (dialogContext.mounted) Navigator.pop(dialogContext, result);
          }, child: const Text('Create'))],
      ),
    ));
    nameController.dispose();
    if (created != null && mounted) setState(() => _selectedCategoryId = created.id);
  }

  static const _fieldNames = [
    'name',
    'designation',
    'company',
    'phone',
    'email',
    'website',
    'address',
    'notes',
  ];

  @override
  void initState() {
    super.initState();
    _restoreCategory();
    final card = widget.parsedCard.card;
    final values = {
      'name': card.name,
      'designation': card.designation,
      'company': card.company,
      'phone': card.phone,
      'email': card.email,
      'website': card.website,
      'address': card.address,
      'notes': card.notes,
    };
    for (final field in _fieldNames) {
      final node = FocusNode();
      node.addListener(() {
        if (node.hasFocus) _focusedField = field;
      });
      _focusNodes[field] = node;
      _controllers[field] = TextEditingController(text: values[field]);
    }
  }

  Future<void> _restoreCategory() async {
    final prefs = SharedPreferencesAsync();
    final value = await prefs.getString('cardscan_last_category_id');
    if (value != null && mounted) setState(() => _selectedCategoryId = value);
  }

  @override
  void dispose() {
    for (final controller in _controllers.values) {
      controller.dispose();
    }
    for (final node in _focusNodes.values) {
      node.dispose();
    }
    super.dispose();
  }

  bool get _isDirty => _fieldNames.any(
    (field) => _controllers[field]!.text != _originalValue(field),
  );

  String _originalValue(String field) {
    final card = widget.parsedCard.card;
    return switch (field) {
      'name' => card.name,
      'designation' => card.designation,
      'company' => card.company,
      'phone' => card.phone,
      'email' => card.email,
      'website' => card.website,
      'address' => card.address,
      _ => card.notes,
    };
  }

  bool get _valid => ReviewValidation.isValid(
    name: _controllers['name']!.text,
    company: _controllers['company']!.text,
    phone: _controllers['phone']!.text,
    email: _controllers['email']!.text,
  );

  Future<bool> _confirmLeave({required bool discard}) async {
    return await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: Text(
              discard ? 'Discard this card?' : 'Leave without saving?',
            ),
            content: const Text('Your edits will be lost.'),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Keep editing'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: Text(discard ? 'Discard' : 'Leave'),
              ),
            ],
          ),
        ) ??
        false;
  }

  Future<void> _discard() async {
    if (!await _confirmLeave(discard: true) || !mounted) return;
    _allowPop = true;
    Navigator.of(context).popUntil((route) => route.isFirst);
  }

  Future<void> _save() async {
    if (!_valid || _saving) return;
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() => _saving = true);
    var card = BusinessCard(
      name: _controllers['name']!.text.trim(),
      designation: _controllers['designation']!.text.trim(),
      company: _controllers['company']!.text.trim(),
      phone: _controllers['phone']!.text.trim(),
      email: _controllers['email']!.text.trim(),
      website: _controllers['website']!.text.trim(),
      address: _controllers['address']!.text.trim(),
      notes: _controllers['notes']!.text.trim(),
      categoryId: _selectedCategoryId,
      scannedAt: widget.parsedCard.card.scannedAt,
    );
    final user = ref.read(authProvider).asData?.value;
    final db = LocalDb.instance;
    await SharedPreferencesAsync().setString('cardscan_last_category_id', _selectedCategoryId);
    final existing = (await db.getAll()).where((saved) =>
      saved.card.cardId != card.cardId && CategoryLogic.sameContact(
        card.email, card.phone, saved.card.email, saved.card.phone,
      )).firstOrNull;
    if (existing != null) {
      final categories = await db.getCategories();
      final existingCategory = categories.where((item) => item.id == existing.card.categoryId).firstOrNull?.name ?? 'General';
      final choice = await _askLocalDuplicateChoice(existingCategory);
      if (!mounted) return;
      if (choice == null || choice == _DuplicateChoice.skip) {
        setState(() => _saving = false);
        return;
      }
      if (choice == _DuplicateChoice.updateExisting) {
        card = card.copyWith(cardId: existing.card.cardId, categoryId: existing.card.categoryId);
        await db.update(existing.id, card, syncEmail: user?.email);
        try { await db.saveCardPhotos(card.cardId, widget.imagePaths); } catch (_) {}
        ref.invalidate(savedCardsProvider);
        if (!mounted) return;
        final messenger = ScaffoldMessenger.of(context);
        _allowPop = true;
        Navigator.of(context).popUntil((route) => route.isFirst);
        messenger.showSnackBar(SnackBar(content: Text('Updated the contact in $existingCategory.')));
        return;
      }
    }
    int localId;
    try {
      localId = await db.insert(
        card,
        syncStatus: user == null
            ? CardSyncStatus.localOnly
            : CardSyncStatus.pending,
        syncEmail: user?.email,
      );
    } catch (_) {
      if (mounted) {
        setState(() => _saving = false);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('The card could not be saved. Please try again.'),
          ),
        );
      }
      return;
    }
    try {
      await db.saveCardPhotos(card.cardId, widget.imagePaths);
    } catch (_) {
      // Image retention is optional; reviewed contact fields remain saved.
    }

    var message = 'Saved on this device. Sign in to back up to Google Sheets.';
    if (user != null) {
      try {
        final sheets = ref.read(sheetsServiceProvider);
        final duplicate = await sheets.findDuplicate(user.email, card);
        if (duplicate == null) {
          await sheets.appendCard(user.email, card);
          await db.setSyncStatus(
            localId,
            CardSyncStatus.synced,
            syncEmail: user.email,
          );
          message =
              '${sheets.takeNotice(user.email) ?? ''}Card saved to Google Sheets.';
        } else {
          final choice = await _askDuplicateChoice(duplicate);
          if (!mounted) return;
          switch (choice) {
            case _DuplicateChoice.skip:
            case null:
              await db.setSyncStatus(localId, CardSyncStatus.localOnly);
              message = 'Card saved locally. Google Sheets backup was skipped.';
              break;
            case _DuplicateChoice.saveAnyway:
              await sheets.appendCard(user.email, card);
              await db.setSyncStatus(
                localId,
                CardSyncStatus.synced,
                syncEmail: user.email,
              );
              message =
                  '${sheets.takeNotice(user.email) ?? ''}Card saved to Google Sheets.';
              break;
            case _DuplicateChoice.updateExisting:
              await sheets.updateExisting(
                user.email,
                duplicate.rowNumber,
                card,
              );
              await db.setSyncStatus(
                localId,
                CardSyncStatus.synced,
                syncEmail: user.email,
              );
              message =
                  '${sheets.takeNotice(user.email) ?? ''}Existing Google Sheets contact updated.';
              break;
          }
        }
      } on SheetsSyncException catch (error) {
        message = error.message;
        if (error.statusCode == 401 || error.statusCode == 403) {
          message =
              '${error.message} The card is pending locally; sign out and sign in again to reconnect.';
        }
      } catch (_) {
        message = 'Card saved locally and is waiting to sync to Google Sheets.';
      }
    }

    ref.invalidate(savedCardsProvider);
    if (!mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    _allowPop = true;
    Navigator.of(context).popUntil((route) => route.isFirst);
    messenger.showSnackBar(SnackBar(content: Text(message)));
  }

  Future<_DuplicateChoice?> _askDuplicateChoice(SheetDuplicate duplicate) {
    final matched = [
      if (duplicate.emailMatched) 'email',
      if (duplicate.phoneMatched) 'phone',
    ].join(' and ');
    return showDialog<_DuplicateChoice>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('This contact already exists'),
        content: Text('A saved contact has the same $matched.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, _DuplicateChoice.skip),
            child: const Text('Skip'),
          ),
          TextButton(
            onPressed: () =>
                Navigator.pop(context, _DuplicateChoice.saveAnyway),
            child: const Text('Save anyway'),
          ),
          FilledButton(
            onPressed: () =>
                Navigator.pop(context, _DuplicateChoice.updateExisting),
            child: const Text('Update existing'),
          ),
        ],
      ),
    );
  }

  Future<_DuplicateChoice?> _askLocalDuplicateChoice(String category) => showDialog<_DuplicateChoice>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('This contact already exists'),
      content: Text('Already saved in $category.'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context, _DuplicateChoice.skip), child: const Text('Skip')),
        TextButton(onPressed: () => Navigator.pop(context, _DuplicateChoice.saveAnyway), child: const Text('Save anyway')),
        FilledButton(onPressed: () => Navigator.pop(context, _DuplicateChoice.updateExisting), child: const Text('Update existing')),
      ],
    ),
  );

  Future<void> _showRawText() async {
    final lines = widget.ocrResult.lines;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (context) => SafeArea(
        child: SizedBox(
          height: MediaQuery.sizeOf(context).height * .7,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.all(16),
                child: Text(
                  'Raw text — tap a line to fill the focused field',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              Expanded(
                child: lines.isEmpty
                    ? ListView(
                        children: widget.ocrResult.fullText
                            .split('\n')
                            .where((line) => line.trim().isNotEmpty)
                            .map(
                              (line) => ListTile(
                                title: Text(line),
                                onTap: () => _copyRawLine(context, line),
                              ),
                            )
                            .toList(),
                      )
                    : ListView.builder(
                        itemCount: lines.length,
                        itemBuilder: (context, index) {
                          final line = lines[index];
                          return ListTile(
                            leading: Text(
                              line.imageIndex == 0 ? 'Front' : 'Back',
                            ),
                            title: Text(line.text),
                            onTap: () => _copyRawLine(context, line.text),
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _copyRawLine(BuildContext sheetContext, String text) {
    final field = _focusedField;
    if (field == null) {
      Navigator.pop(sheetContext);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Tap a field first, then choose a raw line.'),
        ),
      );
      return;
    }
    _controllers[field]!.text = text;
    setState(() => _editedFields.add(field));
    _formKey.currentState?.validate();
    Navigator.pop(sheetContext);
  }

  Future<void> _zoomImage(String path) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => Scaffold(
          appBar: AppBar(),
          body: Center(
            child: InteractiveViewer(
              child: Image.file(File(path), fit: BoxFit.contain),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: _allowPop || !_isDirty,
      onPopInvokedWithResult: (didPop, result) async {
        if (!didPop && !_allowPop) {
          if (await _confirmLeave(discard: false) && context.mounted) {
            _allowPop = true;
            Navigator.of(context).pop();
          }
        }
      },
      child: Scaffold(
        backgroundColor: const Color(0xfff3f9f6),
        appBar: AppBar(
          backgroundColor: const Color(0xfff3f9f6),
          title: const Text('Review card', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600)),
          actions: [
            TextButton(
              onPressed: _valid && !_saving ? _save : null,
              child: _saving ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)) : const Text('Save', style: TextStyle(fontWeight: FontWeight.w600)),
            ),
            const SizedBox(width: 6),
          ],
        ),
        body: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
            children: [
              _imageStrip(),
              const SizedBox(height: 14),
              _categoryPicker(),
              const Padding(
                padding: EdgeInsets.only(top: 1, bottom: 8),
                child: Text('Scanned information', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
              ),
              _field(
                'name',
                'Name',
                textCapitalization: TextCapitalization.words,
                validator: (_) => ReviewValidation.validateIdentity(
                  _controllers['name']!.text,
                  _controllers['company']!.text,
                ),
              ),
              _field(
                'designation',
                'Designation',
                textCapitalization: TextCapitalization.words,
              ),
              _field(
                'company',
                'Company',
                textCapitalization: TextCapitalization.words,
                validator: (_) => ReviewValidation.validateIdentity(
                  _controllers['name']!.text,
                  _controllers['company']!.text,
                ),
              ),
              _field(
                'phone',
                'Phone',
                keyboardType: TextInputType.phone,
                validator: (value) =>
                    ReviewValidation.validatePhone(value ?? ''),
                warning: ReviewValidation.phoneWarning(
                  _controllers['phone']!.text,
                ),
              ),
              _field(
                'email',
                'Email',
                keyboardType: TextInputType.emailAddress,
                validator: (value) =>
                    ReviewValidation.validateEmail(value ?? ''),
              ),
              _field(
                'website',
                'Website',
                keyboardType: TextInputType.url,
                textCapitalization: TextCapitalization.none,
              ),
              _field(
                'address',
                'Address',
                maxLines: 3,
                keyboardType: TextInputType.streetAddress,
                textCapitalization: TextCapitalization.sentences,
              ),
              _field(
                'notes',
                'Notes',
                maxLines: 3,
                textCapitalization: TextCapitalization.sentences,
              ),
              Align(alignment: Alignment.centerLeft, child: TextButton.icon(onPressed: _showRawText, icon: const Icon(Icons.text_snippet_outlined, size: 18), label: const Text('View raw OCR text'))),
            ],
          ),
        ),
        bottomNavigationBar: SafeArea(
          top: false,
          child: Container(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
            decoration: const BoxDecoration(color: Color(0xfff3f9f6), border: Border(top: BorderSide(color: Color(0xffdce9e3)))),
            child: Row(children: [
              Expanded(child: FilledButton.icon(
                onPressed: _valid && !_saving ? _save : null,
                icon: const Icon(Icons.check_circle_outline, size: 18),
                label: Text(_saving ? 'Saving…' : 'Save card'),
                style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(44), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9))),
              )),
              const SizedBox(width: 10),
              OutlinedButton(
                onPressed: () async {
                  if (_isDirty && !await _confirmLeave(discard: false)) return;
                  if (mounted) Navigator.of(context).pop();
                },
                style: OutlinedButton.styleFrom(minimumSize: const Size(78, 44), foregroundColor: const Color(0xff245e50), side: const BorderSide(color: Color(0xffb8d0c6)), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9))),
                child: const Text('Retake'),
              ),
            ]),
          ),
        ),
      ),
    );
  }

  Widget _imageStrip() => SizedBox(
    height: 100,
    child: ListView.separated(
      scrollDirection: Axis.horizontal,
      itemCount: widget.imagePaths.length,
      separatorBuilder: (_, _) => const SizedBox(width: 12),
      itemBuilder: (context, index) {
        final path = widget.imagePaths[index];
        return InkWell(
          onTap: () => _zoomImage(path),
          child: Column(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Image.file(
                  File(path),
                  width: 168,
                  height: 78,
                  fit: BoxFit.cover,
                  errorBuilder: (context, error, stackTrace) => Container(
                  width: 168,
                  height: 78,
                    color: Theme.of(
                      context,
                    ).colorScheme.surfaceContainerHighest,
                    alignment: Alignment.center,
                    child: const Icon(Icons.broken_image_outlined),
                  ),
                ),
              ),
              const SizedBox(height: 4),
              Text(index == 0 ? 'Front' : 'Back', style: const TextStyle(fontSize: 11, color: Color(0xff596c65))),
            ],
          ),
        );
      },
    ),
  );

  Widget _categoryPicker() {
    final categories = ref.watch(categoriesProvider).asData?.value ?? const <CardCategory>[];
    final ids = categories.map((item) => item.id).toSet();
    final selected = ids.contains(_selectedCategoryId) ? _selectedCategoryId : CardCategory.generalId;
    final selectedCategory = categories.where((item) => item.id == selected).firstOrNull;
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(padding: EdgeInsets.only(bottom: 5), child: Text('Category', style: TextStyle(fontSize: 11, color: Color(0xff60736c)))),
          PopupMenuButton<String>(
            tooltip: 'Choose category',
            offset: const Offset(0, 46),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            onSelected: (value) {
              if (value == '__new_category__') { _createCategory(); return; }
              setState(() => _selectedCategoryId = value);
            },
            itemBuilder: (context) => [
              for (final category in categories)
                PopupMenuItem(value: category.id, height: 42, child: Row(children: [
                  CircleAvatar(radius: 6, backgroundColor: Color(category.colorValue)),
                  const SizedBox(width: 9), Expanded(child: Text(category.name, style: const TextStyle(fontSize: 13))),
                  if (category.id == selected) const Icon(Icons.check, size: 16, color: Color(0xff176b5b)),
                ])),
              const PopupMenuDivider(),
              const PopupMenuItem(value: '__new_category__', height: 42, child: Row(children: [Icon(Icons.add, size: 17), SizedBox(width: 8), Text('New category', style: TextStyle(fontSize: 13))])),
            ],
            child: Container(
              height: 40,
              padding: const EdgeInsets.symmetric(horizontal: 11),
              decoration: BoxDecoration(color: Colors.white, border: Border.all(color: const Color(0xffcbded4)), borderRadius: BorderRadius.circular(9)),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                CircleAvatar(radius: 5, backgroundColor: Color(selectedCategory?.colorValue ?? 0xff176b5b)),
                const SizedBox(width: 8),
                Text(selectedCategory?.name ?? 'General', style: const TextStyle(fontSize: 13)),
                const SizedBox(width: 12),
                const Icon(Icons.expand_more, size: 18),
              ]),
            ),
          ),
        ],
      ),
    );
  }

  Widget _field(
    String keyName,
    String label, {
    TextInputType? keyboardType,
    TextCapitalization textCapitalization = TextCapitalization.sentences,
    int maxLines = 1,
    String? Function(String?)? validator,
    String? warning,
  }) {
    final lowConfidence =
        widget.parsedCard.confidence[keyName] == false &&
        !_editedFields.contains(keyName);
    final color = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: TextFormField(
        controller: _controllers[keyName],
        focusNode: _focusNodes[keyName],
        keyboardType:
            keyboardType ??
            (maxLines > 1 ? TextInputType.multiline : TextInputType.text),
        textCapitalization: textCapitalization,
        maxLines: maxLines,
        validator: validator,
        onChanged: (_) {
          setState(() => _editedFields.add(keyName));
          _formKey.currentState?.validate();
        },
        decoration: InputDecoration(
          labelText: label,
          prefixIcon: Icon(switch (keyName) {
            'name' => Icons.person_outline,
            'designation' => Icons.work_outline,
            'company' => Icons.business_outlined,
            'phone' => Icons.call_outlined,
            'email' => Icons.mail_outline,
            'website' => Icons.language_outlined,
            'address' => Icons.location_on_outlined,
            _ => Icons.notes_outlined,
          }, size: 19, color: const Color(0xff55766a)),
          helperText: warning ?? (lowConfidence ? 'Please check' : null),
          helperStyle: TextStyle(
            color: warning != null ? color.tertiary : Colors.deepOrange,
          ),
          enabledBorder: OutlineInputBorder(
            borderSide: BorderSide(color: lowConfidence ? Colors.deepOrange : const Color(0xffd9e7e0)),
            borderRadius: BorderRadius.circular(10),
          ),
          focusedBorder: lowConfidence
              ? OutlineInputBorder(
                  borderSide: const BorderSide(
                    color: Colors.deepOrange,
                    width: 2,
                  ),
                  borderRadius: BorderRadius.circular(12),
                )
              : null,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
          filled: true,
          fillColor: Colors.white,
          contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        ),
      ),
    );
  }
}

enum _DuplicateChoice { skip, saveAnyway, updateExisting }
