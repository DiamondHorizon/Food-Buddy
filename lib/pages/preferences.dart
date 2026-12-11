import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../app_state.dart';
import '../app_theme.dart';
import '../page_header.dart';

class AccountPage extends StatelessWidget {
  final AppState state;
  const AccountPage({super.key, required this.state});

  @override
  Widget build(BuildContext context) {
    final hiddenByPrefs = state.recipes.where((r) => state.autoHideReason(r) != null).length;
    final expiring = state.expiringSoon();

    return Align(
      alignment: Alignment.topLeft,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 760),
        child: ListView(
          padding: pagePadding(context),
          children: [
            // const PageHeader(title: 'Account', subtitle: 'Profile and preferences'),
            // const SizedBox(height: 20),
            // state.signedIn ? _ProfileCard(state: state) : _SignInCard(state: state),
            // const SizedBox(height: 16),
            _SectionCard(
              title: 'Dietary preferences',
              subtitle: hiddenByPrefs == 0
                  ? 'Recipes that don\'t match are hidden on the Recipes page.'
                  : '$hiddenByPrefs recipes hidden. Use the eye icon in the Recipes search bar to see them.',
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final tag in dietTagOptions)
                      FilterChip(
                        label: Text(tag),
                        selected: state.dietTags.contains(tag),
                        onSelected: (on) => state.setDietTag(tag, on),
                      ),
                  ],
                ),
                const SizedBox(height: 20),
                Text('Avoid ingredients', style: Theme.of(context).textTheme.titleSmall),
                const SizedBox(height: 8),
                _AvoidIngredientsInput(state: state),
              ],
            ),
            const SizedBox(height: 16),
            _SectionCard(
              title: 'Notifications & display',
              children: [
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  secondary: const Icon(Icons.notifications_none),
                  title: const Text('Expiration reminders'),
                  subtitle: Text(
                    !state.expirationReminders
                        ? 'Off'
                        : expiring.isEmpty
                            ? 'On — nothing expires in the next 7 days'
                            : 'On — ${expiring.length} items expire soon (see Inventory)',
                  ),
                  value: state.expirationReminders,
                  onChanged: state.setExpirationReminders,
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  secondary: const Icon(Icons.dark_mode_outlined),
                  title: const Text('Dark mode'),
                  value: state.darkMode,
                  onChanged: (_) => state.toggleDarkMode(),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  secondary: const Icon(Icons.lunch_dining_outlined),
                  title: const Text('Diner-style menu'),
                  subtitle: const Text('Illustrated burger, checkerboard and diner banners'),
                  value: state.stylizedMenu,
                  onChanged: state.setStylizedMenu,
                ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.straighten),
                  title: const Text('Units'),
                  trailing: SegmentedButton<bool>(
                    showSelectedIcon: false,
                    segments: const [
                      ButtonSegment(value: false, label: Text('US')),
                      ButtonSegment(value: true, label: Text('Metric')),
                    ],
                    selected: {state.useMetric},
                    onSelectionChanged: (s) => state.setUseMetric(s.first),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            _ThemePanel(state: state),
          ],
        ),
      ),
    );
  }
}

class _SectionCard extends StatelessWidget {
  final String title;
  final String? subtitle;
  final Widget? trailing;
  final List<Widget> children;
  const _SectionCard({required this.title, this.subtitle, this.trailing, required this.children});

  @override
  Widget build(BuildContext context) {
    final shades = AppShades.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    title,
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: shades.ink),
                  ),
                ),
                ?trailing,
              ],
            ),
            if (subtitle != null) ...[
              const SizedBox(height: 4),
              Text(subtitle!, style: TextStyle(color: shades.muted)),
            ],
            const SizedBox(height: 12),
            ...children,
          ],
        ),
      ),
    );
  }
}

class _SignInCard extends StatefulWidget {
  final AppState state;
  const _SignInCard({required this.state});

  @override
  State<_SignInCard> createState() => _SignInCardState();
}

class _SignInCardState extends State<_SignInCard> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _obscure = true;
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  void _submit() {
    final ok = widget.state.signIn(_email.text, _password.text);
    if (!ok) setState(() => _error = 'Email or password is incorrect.');
  }

  @override
  Widget build(BuildContext context) {
    return _SectionCard(
      title: 'Sign in',
      children: [
        TextField(
          controller: _email,
          keyboardType: TextInputType.emailAddress,
          decoration: const InputDecoration(labelText: 'Email', prefixIcon: Icon(Icons.mail_outline)),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _password,
          obscureText: _obscure,
          onSubmitted: (_) => _submit(),
          decoration: InputDecoration(
            labelText: 'Password',
            prefixIcon: const Icon(Icons.lock_outline),
            errorText: _error,
            suffixIcon: IconButton(
              tooltip: _obscure ? 'Show password' : 'Hide password',
              icon: Icon(_obscure ? Icons.visibility_outlined : Icons.visibility_off_outlined),
              onPressed: () => setState(() => _obscure = !_obscure),
            ),
          ),
        ),
        const SizedBox(height: 16),
        FilledButton(onPressed: _submit, child: const Text('Sign in')),
      ],
    );
  }
}

class _ProfileCard extends StatelessWidget {
  final AppState state;
  const _ProfileCard({required this.state});

  String get _initials {
    final parts = state.accountName.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty);
    final initials = parts.take(2).map((p) => p[0].toUpperCase()).join();
    return initials.isEmpty ? '?' : initials;
  }

  Future<void> _editProfile(BuildContext context) async {
    final name = TextEditingController(text: state.accountName);
    final email = TextEditingController(text: state.accountEmail);
    final saved = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Edit profile'),
        content: SizedBox(
          width: 400,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: name, decoration: const InputDecoration(labelText: 'Name')),
              const SizedBox(height: 12),
              TextField(controller: email, decoration: const InputDecoration(labelText: 'Email')),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Save')),
        ],
      ),
    );
    if (saved == true) state.updateProfile(name: name.text, email: email.text);
  }

  Future<void> _changePassword(BuildContext context) async {
    final changed = await showDialog<bool>(
      context: context,
      builder: (_) => _ChangePasswordDialog(state: state),
    );
    if (changed == true && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Password updated.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final shades = AppShades.of(context);
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 32,
                  backgroundColor: scheme.primary,
                  child: Text(
                    _initials,
                    style: TextStyle(
                      color: scheme.onPrimary,
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(state.accountName,
                          style: text.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
                      const SizedBox(height: 2),
                      Text(state.accountEmail, style: TextStyle(color: shades.muted)),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                OutlinedButton.icon(
                  onPressed: () => _editProfile(context),
                  icon: const Icon(Icons.edit_outlined),
                  label: const Text('Edit profile'),
                ),
                OutlinedButton.icon(
                  onPressed: () => _changePassword(context),
                  icon: const Icon(Icons.lock_outline),
                  label: const Text('Change password'),
                ),
                TextButton.icon(
                  onPressed: state.signOut,
                  icon: const Icon(Icons.logout),
                  label: const Text('Sign out'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _ChangePasswordDialog extends StatefulWidget {
  final AppState state;
  const _ChangePasswordDialog({required this.state});

  @override
  State<_ChangePasswordDialog> createState() => _ChangePasswordDialogState();
}

class _ChangePasswordDialogState extends State<_ChangePasswordDialog> {
  final _current = TextEditingController();
  final _next = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _current.dispose();
    _next.dispose();
    super.dispose();
  }

  void _submit() {
    if (_next.text.length < 6) {
      setState(() => _error = 'New password must be at least 6 characters.');
      return;
    }
    if (!widget.state.changePassword(_current.text, _next.text)) {
      setState(() => _error = 'Current password is incorrect.');
      return;
    }
    Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Change password'),
      content: SizedBox(
        width: 400,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _current,
              obscureText: true,
              decoration: const InputDecoration(labelText: 'Current password'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _next,
              obscureText: true,
              onSubmitted: (_) => _submit(),
              decoration: InputDecoration(labelText: 'New password', errorText: _error),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
        FilledButton(onPressed: _submit, child: const Text('Update')),
      ],
    );
  }
}

class _AvoidIngredientsInput extends StatefulWidget {
  final AppState state;
  const _AvoidIngredientsInput({required this.state});

  @override
  State<_AvoidIngredientsInput> createState() => _AvoidIngredientsInputState();
}

class _AvoidIngredientsInputState extends State<_AvoidIngredientsInput> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _add() {
    for (final part in _controller.text.split(',')) {
      widget.state.addAvoidIngredient(part);
    }
    _controller.clear();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _controller,
                onSubmitted: (_) => _add(),
                decoration: const InputDecoration(
                  hintText: 'e.g. peanut, shellfish, mushroom',
                ),
              ),
            ),
            const SizedBox(width: 8),
            IconButton.filledTonal(
              tooltip: 'Add',
              onPressed: _add,
              icon: const Icon(Icons.add),
            ),
          ],
        ),
        if (widget.state.avoidIngredients.isNotEmpty) ...[
          const SizedBox(height: 10),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final item in widget.state.avoidIngredients)
                InputChip(
                  avatar: const Icon(Icons.block, size: 16),
                  label: Text(item),
                  onDeleted: () => widget.state.removeAvoidIngredient(item),
                ),
            ],
          ),
        ],
      ],
    );
  }
}

class _ThemePanel extends StatelessWidget {
  final AppState state;
  const _ThemePanel({required this.state});

  static const _pages = [
    ('Home', AppColors.homeAccent),
    ('Inventory', AppColors.inventoryAccent),
    ('Recipes', AppColors.recipesAccent),
    ('Account', AppColors.accountAccent),
  ];

  Future<void> _pick(BuildContext context, String page, Color current, Color fallback) async {
    final result = await showDialog<Color>(
      context: context,
      builder: (_) => _ColorWheelDialog(title: page, initial: current, fallback: fallback),
    );
    if (result == null) return;
    state.setPageAccent(page, result.toARGB32() == fallback.toARGB32() ? null : result);
  }

  @override
  Widget build(BuildContext context) {
    return _SectionCard(
      title: 'Page colors',
      trailing: TextButton(
        onPressed: state.pageAccents.isEmpty ? null : state.resetPageAccents,
        child: const Text('Reset to default'),
      ),
      children: [
        for (final (page, fallback) in _pages)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Row(
              children: [
                Expanded(child: Text(page, style: const TextStyle(fontSize: 15))),
                _ColorButton(
                  color: state.pageAccents[page] ?? fallback,
                  onTap: () => _pick(context, page, state.pageAccents[page] ?? fallback, fallback),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _ColorButton extends StatelessWidget {
  final Color color;
  final VoidCallback onTap;
  const _ColorButton({required this.color, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: 'Change color',
      child: InkWell(
        onTap: onTap,
        customBorder: const CircleBorder(),
        child: Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: color,
            shape: BoxShape.circle,
            border: Border.all(color: AppShades.of(context).ink.withValues(alpha: 0.25), width: 2),
          ),
        ),
      ),
    );
  }
}

class _ColorWheelDialog extends StatefulWidget {
  final String title;
  final Color initial;
  final Color fallback;
  const _ColorWheelDialog({required this.title, required this.initial, required this.fallback});

  @override
  State<_ColorWheelDialog> createState() => _ColorWheelDialogState();
}

class _ColorWheelDialogState extends State<_ColorWheelDialog> {
  late final HSVColor _start = HSVColor.fromColor(widget.initial);
  late double _hue = _start.hue;
  late double _saturation = _start.saturation;

  Color get _color => HSVColor.fromAHSV(1, _hue, _saturation, 1).toColor();

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Row(
        children: [
          Expanded(child: Text(widget.title)),
          Container(
            width: 28,
            height: 28,
            decoration: BoxDecoration(color: _color, shape: BoxShape.circle),
          ),
        ],
      ),
      content: SizedBox(
        width: 260,
        height: 260,
        child: _ColorWheel(
          hue: _hue,
          saturation: _saturation,
          onChanged: (hue, saturation) => setState(() {
            _hue = hue;
            _saturation = saturation;
          }),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, widget.fallback),
          child: const Text('Reset'),
        ),
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
        FilledButton(onPressed: () => Navigator.pop(context, _color), child: const Text('Done')),
      ],
    );
  }
}

class _ColorWheel extends StatelessWidget {
  final double hue;
  final double saturation;
  final void Function(double hue, double saturation) onChanged;
  const _ColorWheel({required this.hue, required this.saturation, required this.onChanged});

  void _handle(Offset position, Size size) {
    final center = size.center(Offset.zero);
    final delta = position - center;
    final radius = size.shortestSide / 2;
    final angle = math.atan2(delta.dy, delta.dx) * 180 / math.pi;
    onChanged((angle + 360) % 360, (delta.distance / radius).clamp(0.0, 1.0).toDouble());
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final size = constraints.biggest;
        return GestureDetector(
          onPanDown: (d) => _handle(d.localPosition, size),
          onPanUpdate: (d) => _handle(d.localPosition, size),
          child: CustomPaint(
            size: size,
            painter: _ColorWheelPainter(hue: hue, saturation: saturation),
          ),
        );
      },
    );
  }
}

class _ColorWheelPainter extends CustomPainter {
  final double hue;
  final double saturation;
  _ColorWheelPainter({required this.hue, required this.saturation});

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = size.shortestSide / 2;
    final rect = Rect.fromCircle(center: center, radius: radius);

    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..shader = SweepGradient(
          colors: [
            for (var h = 0; h <= 360; h += 60) HSVColor.fromAHSV(1, (h % 360).toDouble(), 1, 1).toColor(),
          ],
        ).createShader(rect),
    );
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..shader = const RadialGradient(
          colors: [Colors.white, Color(0x00FFFFFF)],
        ).createShader(rect),
    );

    final angle = hue * math.pi / 180;
    final marker = center + Offset(math.cos(angle), math.sin(angle)) * (saturation * radius);
    canvas.drawCircle(
      marker,
      11,
      Paint()..color = HSVColor.fromAHSV(1, hue, saturation, 1).toColor(),
    );
    canvas.drawCircle(
      marker,
      11,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..color = Colors.white,
    );
    canvas.drawCircle(
      marker,
      12.5,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = Colors.black26,
    );
  }

  @override
  bool shouldRepaint(_ColorWheelPainter oldDelegate) =>
      oldDelegate.hue != hue || oldDelegate.saturation != saturation;
}