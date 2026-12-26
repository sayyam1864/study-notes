import 'package:provider/provider.dart';

import '../../core/api_client.dart';
import '../../state/auth_provider.dart';
import '../../state/settings_provider.dart';
import '../../theme/app_theme.dart';
import '../../ui.dart';
import '../../widgets/app_shell.dart';
import '../../widgets/buttons.dart';
import '../../widgets/feedback.dart';
import '../../widgets/glass.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<SettingsProvider>();
    return PageBody(
      child: ListView(
        padding: EdgeInsets.only(bottom: bottomNavClearance(context)),
        children: [
          const PageHeader(title: 'Settings', subtitle: 'Make Study Notes comfortable for you'),
          const SizedBox(height: 22),
          const _ProfileCard(),
          const SizedBox(height: 18),
          _Section(
            icon: Icons.palette_outlined,
            title: 'Appearance',
            children: [
              _SwitchRow(
                title: 'Dark mode',
                subtitle: 'Deep aurora theme. Turn off for a light, airy look.',
                value: s.darkMode,
                onChanged: s.setDarkMode,
              ),
              _SwitchRow(
                title: 'Reduce motion',
                subtitle: 'Stop the animated background and soften transitions.',
                value: s.reduceMotion,
                onChanged: s.setReduceMotion,
              ),
            ],
          ),
          const SizedBox(height: 18),
          _Section(
            icon: Icons.accessibility_new_rounded,
            title: 'Accessibility',
            children: [
              const _Label(title: 'Text size', subtitle: 'Applies across the whole app.'),
              const SizedBox(height: 12),
              SegmentedButton<TextSize>(
                showSelectedIcon: false,
                segments: [
                  for (final t in TextSize.values) ButtonSegment(value: t, label: Text(t.label, style: TextStyle(fontSize: 13 * t.scale))),
                ],
                selected: {s.textSize},
                onSelectionChanged: (v) => s.setTextSize(v.first),
              ),
              const SizedBox(height: 10),
              const _Preview(),
              const SizedBox(height: 22),
              const _Label(title: 'Colour vision', subtitle: 'Accent colours tuned to stay distinguishable.'),
              const SizedBox(height: 12),
              LayoutBuilder(builder: (context, c) {
                final cols = c.maxWidth >= 560 ? 2 : 1;
                final w = (c.maxWidth - 10 * (cols - 1)) / cols;
                return Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    for (final m in ColorBlindMode.values)
                      SizedBox(
                          width: w, child: _ColorModeOption(mode: m, selected: s.colorBlindMode == m, onTap: () => s.setColorBlindMode(m))),
                  ],
                );
              }),
              const SizedBox(height: 14),
              _SwitchRow(
                title: 'High contrast',
                subtitle: 'Solid surfaces, bold outlines and maximum text contrast.',
                value: s.highContrast,
                onChanged: s.setHighContrast,
              ),
            ],
          ),
          const SizedBox(height: 18),
          const _Section(
            icon: Icons.keyboard_alt_outlined,
            title: 'Keyboard shortcuts',
            children: [
              _Shortcut(keys: 'Ctrl + N', action: 'New note'),
              _Shortcut(keys: 'Ctrl + K', action: 'Search notes'),
              _Shortcut(keys: 'Ctrl + S', action: 'Save while editing'),
              _Shortcut(keys: 'Ctrl + E', action: 'Edit the open note'),
              _Shortcut(keys: 'Ctrl + B / I / U', action: 'Bold, italic, underline in the editor'),
              _Shortcut(keys: 'Esc', action: 'Close the open note'),
            ],
          ),
          const SizedBox(height: 18),
          _Section(
            icon: Icons.info_outline_rounded,
            title: 'About',
            children: [
              Text(
                'Study Notes started as a Human-Computer Interaction semester project at COMSATS University. '
                'It is built with Flutter and a Flask REST API.',
                style: Theme.of(context).textTheme.bodyMedium,
              ),
              const SizedBox(height: 8),
              Text('Version 2.0.0', style: Theme.of(context).textTheme.bodySmall),
            ],
          ),
          const SizedBox(height: 18),
          GhostButton(
            label: 'Sign out',
            icon: Icons.logout_rounded,
            color: context.aurora.danger,
            expand: true,
            onPressed: () => signOutFlow(context),
          ),
        ],
      ),
    );
  }
}

class _ProfileCard extends StatelessWidget {
  const _ProfileCard();

  Future<void> _editName(BuildContext context, String current) async {
    final ctrl = TextEditingController(text: current);
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Display name'),
        content: SizedBox(
          width: 360,
          child: TextField(
            controller: ctrl,
            autofocus: true,
            maxLength: 80,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(labelText: 'Name shown to people you share with'),
            onSubmitted: (v) => Navigator.pop(ctx, v),
          ),
        ),
        actionsPadding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          PrimaryButton(label: 'Save', compact: true, onPressed: () => Navigator.pop(ctx, ctrl.text)),
        ],
      ),
    );
    ctrl.dispose();
    if (name == null || !context.mounted) return;
    try {
      await context.read<AuthProvider>().updateDisplayName(name.trim());
      if (context.mounted) showToast(context, 'Name updated');
    } on ApiException catch (e) {
      if (context.mounted) showToast(context, e.message, type: ToastType.error);
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthProvider>().user;
    final text = Theme.of(context).textTheme;
    return GlassPanel(
      child: Row(
        children: [
          UserAvatar(initials: user?.initials ?? '?', size: 58),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(user?.displayName ?? '', style: text.titleLarge, maxLines: 1, overflow: TextOverflow.ellipsis),
                const SizedBox(height: 2),
                Text(user?.email ?? '', style: text.bodyMedium, maxLines: 1, overflow: TextOverflow.ellipsis),
              ],
            ),
          ),
          GlassIconButton(icon: Icons.edit_outlined, tooltip: 'Edit name', onPressed: () => _editName(context, user?.displayName ?? '')),
        ],
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.icon, required this.title, required this.children});

  final IconData icon;
  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final a = context.aurora;
    return GlassPanel(
      padding: const EdgeInsets.fromLTRB(22, 20, 22, 22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(children: [
            Icon(icon, color: a.accent),
            const SizedBox(width: 12),
            Semantics(header: true, child: Text(title, style: Theme.of(context).textTheme.titleLarge)),
          ]),
          const SizedBox(height: 18),
          ...children,
        ],
      ),
    );
  }
}

class _Label extends StatelessWidget {
  const _Label({required this.title, this.subtitle});

  final String title;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: text.titleMedium),
        if (subtitle != null) ...[const SizedBox(height: 2), Text(subtitle!, style: text.bodySmall)],
      ],
    );
  }
}

class _SwitchRow extends StatelessWidget {
  const _SwitchRow({required this.title, required this.subtitle, required this.value, required this.onChanged});

  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return MergeSemantics(
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => onChanged(!value),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(
            children: [
              Expanded(child: _Label(title: title, subtitle: subtitle)),
              const SizedBox(width: 12),
              Switch(value: value, onChanged: onChanged),
            ],
          ),
        ),
      ),
    );
  }
}

class _Preview extends StatelessWidget {
  const _Preview();

  @override
  Widget build(BuildContext context) {
    final a = context.aurora;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: a.glass,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: a.glassBorder),
      ),
      child: Text(
        'Preview: Fitts\'s law predicts that the time to reach a target depends on its distance and size.',
        style: Theme.of(context).textTheme.bodyLarge,
      ),
    );
  }
}

class _ColorModeOption extends StatelessWidget {
  const _ColorModeOption({required this.mode, required this.selected, required this.onTap});

  final ColorBlindMode mode;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final a = context.aurora;
    final (c1, c2) = AppTheme.accents(mode);
    return Semantics(
      selected: selected,
      button: true,
      label: '${mode.label}: ${mode.description}',
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: selected ? a.accent.withValues(alpha: a.highContrast ? 0 : 0.14) : a.glass,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: selected ? a.accent : a.glassBorder, width: selected ? 2 : 1),
          ),
          child: Row(
            children: [
              _Swatch(color: c1),
              const SizedBox(width: 4),
              _Swatch(color: c2),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(mode.label, style: TextStyle(color: a.textPrimary, fontWeight: FontWeight.w700)),
                    Text(mode.description, style: Theme.of(context).textTheme.bodySmall),
                  ],
                ),
              ),
              if (selected) Icon(Icons.check_circle_rounded, color: a.accent),
            ],
          ),
        ),
      ),
    );
  }
}

class _Swatch extends StatelessWidget {
  const _Swatch({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) =>
      Container(width: 22, height: 22, decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(7)));
}

class _Shortcut extends StatelessWidget {
  const _Shortcut({required this.keys, required this.action});

  final String keys;
  final String action;

  @override
  Widget build(BuildContext context) {
    final a = context.aurora;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: a.glass,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: a.glassBorder),
            ),
            child: Text(keys, style: TextStyle(color: a.textPrimary, fontWeight: FontWeight.w600, fontSize: 12.5, fontFamily: 'monospace')),
          ),
          const SizedBox(width: 14),
          Expanded(child: Text(action, style: Theme.of(context).textTheme.bodyMedium)),
        ],
      ),
    );
  }
}
