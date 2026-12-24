import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/radar_provider.dart';

class AddCustomSourceDialog extends StatefulWidget {
  const AddCustomSourceDialog({super.key});

  static Future<void> show(BuildContext context) {
    return showDialog<void>(
      context: context,
      builder: (_) => const AddCustomSourceDialog(),
    );
  }

  @override
  State<AddCustomSourceDialog> createState() => _AddCustomSourceDialogState();
}

class _AddCustomSourceDialogState extends State<AddCustomSourceDialog> {
  final _nameCtrl = TextEditingController();
  final _urlCtrl = TextEditingController();
  final _noteCtrl = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _urlCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final name = _nameCtrl.text.trim();
    final url = _urlCtrl.text.trim();
    if (name.isEmpty) {
      setState(() => _error = 'Please enter a site name.');
      return;
    }
    if (!url.startsWith('https://') && !url.startsWith('http://')) {
      setState(() => _error = 'URL must start with https:// or http://');
      return;
    }
    try {
      await context.read<RadarProvider>().addCustomSource(
            name: name,
            urlTemplate: url,
            subtitle: _noteCtrl.text.trim(),
          );
      if (mounted) Navigator.pop(context);
    } catch (e) {
      setState(() => _error = e.toString().replaceFirst('FormatException: ', ''));
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return AlertDialog(
      title: const Text('Add Custom Site'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Add any website you want to choose from when searching songs. Use {query} where the song name should go.',
              style: TextStyle(fontSize: 12, color: cs.onSurface.withValues(alpha: 0.7)),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _nameCtrl,
              autofocus: true,
              decoration: const InputDecoration(
                labelText: 'Site Name',
                hintText: 'e.g. Artist Official Store',
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _urlCtrl,
              keyboardType: TextInputType.url,
              decoration: const InputDecoration(
                labelText: 'Search URL Template',
                hintText: 'https://example.com/search?q={query}',
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _noteCtrl,
              decoration: const InputDecoration(
                labelText: 'Description (optional)',
                hintText: 'e.g. Direct audio downloads',
              ),
            ),
            if (_error != null) ...[
              const SizedBox(height: 8),
              Text(_error!, style: TextStyle(fontSize: 12, color: cs.error)),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
        FilledButton(onPressed: _save, child: const Text('Add Site')),
      ],
    );
  }
}
