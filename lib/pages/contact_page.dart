import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

import '../app_state.dart';
import '../app_theme.dart';
import '../page_header.dart';

class ContactPage extends StatefulWidget {
  final AppState state;
  final VoidCallback? onOpenFaq;

  const ContactPage({super.key, required this.state, this.onOpenFaq});

  @override
  State<ContactPage> createState() => _ContactPageState();
}

class _ContactPageState extends State<ContactPage> {
  final _subjectController = TextEditingController();
  final _messageController = TextEditingController();
  String _topic = 'General Feedback';
  bool _includeDiagnostics = true;

  static const _topics = [
    'General Feedback',
    'Bug Report',
    'Feature Request',
    'Recipe / Data Issue',
    'Account & Support',
  ];

  static const _supportEmail = 'support@foodbuddy.app';
  static const _feedbackEmail = 'feedback@foodbuddy.app';
  static const _repoUrl = 'https://github.com/food-buddy/food-buddy';

  @override
  void dispose() {
    _subjectController.dispose();
    _messageController.dispose();
    super.dispose();
  }

  void _copyToClipboard(String label, String value) {
    Clipboard.setData(ClipboardData(text: value));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('$label copied to clipboard.')),
    );
  }

  String _composePayload() {
    final buffer = StringBuffer()
      ..writeln('To: $_feedbackEmail')
      ..writeln('Category: $_topic')
      ..writeln(
        'Subject: ${_subjectController.text.trim().isEmpty ? _topic : _subjectController.text.trim()}',
      )
      ..writeln()
      ..writeln(_messageController.text.trim());

    if (_includeDiagnostics) {
      buffer
        ..writeln()
        ..writeln('--- App Diagnostics ---')
        ..writeln('App Version: 1.0.0')
        ..writeln('Theme: ${widget.state.darkMode ? "Dark" : "Light"}')
        ..writeln('Units: ${widget.state.useMetric ? "Metric" : "US"}')
        ..writeln('Inventory Items: ${widget.state.ingredients.length}')
        ..writeln('Saved Recipes: ${widget.state.recipes.length}');
    }
    return buffer.toString();
  }

  Future<void> _sendFeedback() async {
    if (_messageController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter a message before sending.')),
      );
      return;
    }

    final payload = _composePayload();
    final subject = _subjectController.text.trim().isEmpty
        ? 'Food Buddy: $_topic'
        : 'Food Buddy: ${_subjectController.text.trim()}';

    final box = context.findRenderObject() as RenderBox?;
    final origin =
        box != null ? box.localToGlobal(Offset.zero) & box.size : null;

    await SharePlus.instance.share(
      ShareParams(
        text: payload,
        subject: subject,
        sharePositionOrigin: origin,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final shades = AppShades.of(context);

    return Align(
      alignment: Alignment.topLeft,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 760),
        child: ListView(
          padding: pagePadding(context),
          children: [
            PageHeader(
              title: 'Contact & Feedback',
              subtitle: 'Get help, report a bug, or share ideas for Food Buddy',
              action: widget.onOpenFaq == null
                  ? null
                  : OutlinedButton.icon(
                      onPressed: widget.onOpenFaq,
                      icon: const Icon(Icons.help_outline, size: 18),
                      label: const Text('View FAQ'),
                    ),
            ),
            const SizedBox(height: 16),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Support channels',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: shades.ink,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Tap any contact option to copy it to your clipboard.',
                      style: TextStyle(color: shades.muted),
                    ),
                    const SizedBox(height: 12),
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(Icons.support_agent_outlined),
                      title: const Text('Help & Technical Support'),
                      subtitle: const Text('$_supportEmail · Typical response within 1–2 business days'),
                      trailing: IconButton(
                        tooltip: 'Copy support email',
                        icon: const Icon(Icons.copy, size: 18),
                        onPressed: () =>
                            _copyToClipboard('Support email', _supportEmail),
                      ),
                      onTap: () =>
                          _copyToClipboard('Support email', _supportEmail),
                    ),
                    const Divider(height: 1),
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(Icons.rate_review_outlined),
                      title: const Text('Product Feedback & Suggestions'),
                      subtitle: const Text(_feedbackEmail),
                      trailing: IconButton(
                        tooltip: 'Copy feedback email',
                        icon: const Icon(Icons.copy, size: 18),
                        onPressed: () =>
                            _copyToClipboard('Feedback email', _feedbackEmail),
                      ),
                      onTap: () =>
                          _copyToClipboard('Feedback email', _feedbackEmail),
                    ),
                    const Divider(height: 1),
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(Icons.code),
                      title: const Text('Issue Tracker & Source'),
                      subtitle: const Text(_repoUrl),
                      trailing: IconButton(
                        tooltip: 'Copy repository link',
                        icon: const Icon(Icons.copy, size: 18),
                        onPressed: () =>
                            _copyToClipboard('Repository URL', _repoUrl),
                      ),
                      onTap: () =>
                          _copyToClipboard('Repository URL', _repoUrl),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Send a message',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: shades.ink,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Compose your message below and send it through your device\'s mail or share sheet, or copy it directly.',
                      style: TextStyle(color: shades.muted),
                    ),
                    const SizedBox(height: 16),
                    DropdownButtonFormField<String>(
                      initialValue: _topic,
                      decoration: const InputDecoration(
                        labelText: 'Topic',
                        prefixIcon: Icon(Icons.category_outlined),
                      ),
                      items: [
                        for (final t in _topics)
                          DropdownMenuItem(value: t, child: Text(t)),
                      ],
                      onChanged: (val) {
                        if (val != null) setState(() => _topic = val);
                      },
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _subjectController,
                      decoration: const InputDecoration(
                        labelText: 'Subject (optional)',
                        prefixIcon: Icon(Icons.subject),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _messageController,
                      minLines: 4,
                      maxLines: 8,
                      decoration: const InputDecoration(
                        labelText: 'How can we help?',
                        alignLabelWithHint: true,
                        hintText: 'Describe your question, bug, or feature idea...',
                      ),
                    ),
                    const SizedBox(height: 8),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Include basic app diagnostics'),
                      subtitle: const Text(
                        'App version, theme, unit mode, and item counts (no personal recipes or ingredients)',
                      ),
                      value: _includeDiagnostics,
                      onChanged: (v) => setState(() => _includeDiagnostics = v),
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      children: [
                        FilledButton.icon(
                          onPressed: _sendFeedback,
                          icon: const Icon(Icons.send_outlined),
                          label: const Text('Share / Send via Mail'),
                        ),
                        OutlinedButton.icon(
                          onPressed: () {
                            if (_messageController.text.trim().isEmpty) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text('Enter a message first to copy.'),
                                ),
                              );
                              return;
                            }
                            _copyToClipboard('Feedback message', _composePayload());
                          },
                          icon: const Icon(Icons.copy_all_outlined),
                          label: const Text('Copy formatted message'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}