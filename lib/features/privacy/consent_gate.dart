import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

class ConsentGate extends StatefulWidget {
  const ConsentGate({super.key, required this.child});
  final Widget child;
  @override
  State<ConsentGate> createState() => _ConsentGateState();
}

class _ConsentGateState extends State<ConsentGate> {
  static const _key = 'cardscan_privacy_consent_v1';
  final SharedPreferencesAsync _preferences = SharedPreferencesAsync();
  bool? _accepted;
  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final accepted = await _preferences.getBool(_key) ?? false;
    if (mounted) setState(() => _accepted = accepted);
  }

  Future<void> _accept() async {
    await _preferences.setBool(_key, true);
    if (mounted) setState(() => _accepted = true);
  }

  @override
  Widget build(BuildContext context) {
    if (_accepted == null)
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    if (_accepted!) return widget.child;
    return Scaffold(
      appBar: AppBar(title: const Text('Your privacy')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: ListView(
              padding: const EdgeInsets.all(24),
              shrinkWrap: true,
              children: [
                Icon(
                  Icons.privacy_tip_outlined,
                  size: 64,
                  color: Theme.of(context).colorScheme.primary,
                ),
                const SizedBox(height: 20),
                Text(
                  'Before you use CardScan',
                  style: Theme.of(context).textTheme.headlineSmall,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 16),
                const Text(
                  '• Card photos are processed on this phone using on-device text recognition.\n\n• Saved card details are stored on this phone. Card photos are stored in CardScan’s private app folder until you delete them.\n\n• If you sign in, CardScan copies card details to a spreadsheet in your own Google Drive.\n\n• CardScan has no developer backend server. The developer cannot see your local cards or your private spreadsheet.',
                ),
                const SizedBox(height: 22),
                FilledButton(
                  onPressed: _accept,
                  child: const Text('I understand'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
