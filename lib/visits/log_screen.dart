import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../theme.dart';
import 'visit.dart';
import 'visit_controller.dart';

class LogScreen extends ConsumerStatefulWidget {
  const LogScreen({super.key});

  @override
  ConsumerState<LogScreen> createState() => _LogScreenState();
}

class _LogScreenState extends ConsumerState<LogScreen> {
  final _form = GlobalKey<FormState>();
  final _shop = TextEditingController();
  final _outcome = TextEditingController();
  final _note = TextEditingController();
  bool _saving = false;
  bool _failed = false;

  @override
  void dispose() {
    _shop.dispose();
    _outcome.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving) return;
    FocusScope.of(context).unfocus();
    final invalid = _form.currentState!.validateGranularly();
    if (invalid.isNotEmpty) {
      final first = invalid.first;
      // Wait for the error message to be laid out before scrolling to it.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (first.mounted) {
          Scrollable.ensureVisible(
            first.context,
            alignment: 0.5,
            duration: const Duration(milliseconds: 200),
          );
        }
      });
      return;
    }
    setState(() {
      _saving = true;
      _failed = false;
    });
    try {
      final visit = Visit.create(_shop.text, _outcome.text, _note.text);
      await ref.read(visitsProvider.notifier).save(visit);
      if (mounted) Navigator.of(context).pop(true);
    } on Exception {
      if (mounted) {
        setState(() {
          _saving = false;
          _failed = true;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final offline = ref.watch(
      visitsProvider.select((s) => s.connected == false),
    );
    return PopScope(
      canPop: !_saving,
      child: Scaffold(
        appBar: AppBar(
          leading: BackButton(onPressed: _saving ? () {} : null),
          title: const Text(
            'Log visit',
            style: TextStyle(fontWeight: FontWeight.w700),
          ),
          centerTitle: true,
        ),
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 580),
              child: Form(
                key: _form,
                autovalidateMode: AutovalidateMode.onUserInteractionIfError,
                // Keep all three fields mounted so validation includes offscreen input.
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(20),
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _field(
                        'Shop name',
                        'Enter shop name',
                        _shop,
                        requiredMessage: 'Enter a shop name',
                      ),
                      _field(
                        'Outcome',
                        'e.g. Order placed or shop closed',
                        _outcome,
                        requiredMessage: 'Enter an outcome',
                      ),
                      _field(
                        'Note',
                        'Add details for your next visit',
                        _note,
                        requiredMessage: null,
                      ),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(
                            offline
                                ? Icons.cloud_off_outlined
                                : Icons.offline_pin_outlined,
                            color: pine,
                            size: 20,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              offline
                                  ? 'Offline. This visit will sync when you reconnect.'
                                  : 'Saved on this phone first, even without signal.',
                              style: const TextStyle(color: muted),
                            ),
                          ),
                        ],
                      ),
                      if (_failed)
                        const Padding(
                          padding: EdgeInsets.only(top: 16),
                          child: Text(
                            'Couldn’t save on this phone. Check available storage and try again.',
                            style: TextStyle(color: Color(0xFF9D3026)),
                          ),
                        ),
                      const SizedBox(height: 28),
                      FilledButton.icon(
                        onPressed: _saving ? null : _save,
                        icon: const Icon(Icons.check_rounded),
                        label: Text(_saving ? 'Saving…' : 'Save visit'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _field(
    String label,
    String hint,
    TextEditingController controller, {
    required String? requiredMessage,
  }) {
    final optional = requiredMessage == null;
    return Padding(
      padding: const EdgeInsets.only(bottom: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text.rich(
            TextSpan(
              text: label,
              children: [
                if (optional)
                  const TextSpan(
                    text: '  (optional)',
                    style: TextStyle(
                      color: muted,
                      fontSize: 14,
                      fontWeight: FontWeight.normal,
                    ),
                  ),
              ],
            ),
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 8),
          Semantics(
            label: label,
            child: TextFormField(
              controller: controller,
              enabled: !_saving,
              decoration: InputDecoration(hintText: hint),
              textCapitalization: controller == _shop
                  ? TextCapitalization.words
                  : TextCapitalization.sentences,
              textInputAction: optional
                  ? TextInputAction.newline
                  : TextInputAction.next,
              minLines: optional ? 4 : 1,
              maxLines: optional ? 8 : 1,
              validator: (value) =>
                  (value ?? '').trim().isEmpty ? requiredMessage : null,
            ),
          ),
        ],
      ),
    );
  }
}
