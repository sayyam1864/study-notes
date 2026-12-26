import 'package:provider/provider.dart';

import '../core/api_client.dart';
import '../models/models.dart';
import '../state/notes_store.dart';
import '../theme/app_theme.dart';
import '../ui.dart';
import 'buttons.dart';
import 'feedback.dart';
import 'glass.dart';

class SubjectPill extends StatelessWidget {
  const SubjectPill({super.key, required this.subject, this.dense = false});

  final Subject subject;
  final bool dense;

  @override
  Widget build(BuildContext context) => GlassPill(
        label: subject.name,
        color: hexColor(subject.color),
        icon: subjectIcon(subject.icon),
        dense: dense,
      );
}

/// Square icon badge in the subject's colour.
class SubjectBadge extends StatelessWidget {
  const SubjectBadge({super.key, required this.color, required this.icon, this.size = 44});

  final Color color;
  final IconData icon;
  final double size;

  @override
  Widget build(BuildContext context) {
    final a = context.aurora;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(size * 0.32),
        gradient: a.highContrast ? null : LinearGradient(colors: [color, Color.lerp(color, Colors.black, 0.25)!]),
        color: a.highContrast ? color : null,
        boxShadow: a.highContrast ? null : [BoxShadow(color: color.withValues(alpha: 0.4), blurRadius: 14, offset: const Offset(0, 6))],
      ),
      child: Icon(icon, color: Colors.white, size: size * 0.5),
    );
  }
}

/// Create (subject == null) or edit a subject. Returns the saved subject id.
Future<int?> showSubjectEditor(BuildContext context, {Subject? subject}) {
  return showDialog<int>(context: context, builder: (_) => _SubjectEditor(subject: subject));
}

class _SubjectEditor extends StatefulWidget {
  const _SubjectEditor({this.subject});

  final Subject? subject;

  @override
  State<_SubjectEditor> createState() => _SubjectEditorState();
}

class _SubjectEditorState extends State<_SubjectEditor> {
  late final _name = TextEditingController(text: widget.subject?.name ?? '');
  late String _color = widget.subject?.color ?? subjectColors.first;
  late String _icon = widget.subject?.icon ?? 'book';
  String? _error;
  bool _saving = false;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final name = _name.text.trim();
    if (name.isEmpty) {
      setState(() => _error = 'Give your subject a name.');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    final store = context.read<NotesStore>();
    try {
      int id;
      if (widget.subject == null) {
        id = (await store.createSubject(name: name, color: _color, icon: _icon)).id;
      } else {
        await store.updateSubject(widget.subject!, name: name, color: _color, icon: _icon);
        id = widget.subject!.id;
      }
      if (mounted) Navigator.pop(context, id);
    } on ApiException catch (e) {
      setState(() {
        _error = e.message;
        _saving = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final a = context.aurora;
    final color = hexColor(_color);
    final text = Theme.of(context).textTheme;
    return AlertDialog(
      title: Text(widget.subject == null ? 'New subject' : 'Edit subject'),
      content: SizedBox(
        width: 400,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  SubjectBadge(color: color, icon: subjectIcon(_icon), size: 52),
                  const SizedBox(width: 16),
                  Expanded(
                    child: TextField(
                      controller: _name,
                      autofocus: true,
                      maxLength: 60,
                      textCapitalization: TextCapitalization.words,
                      decoration: InputDecoration(
                          labelText: 'Name', hintText: 'e.g. Human-Computer Interaction', errorText: _error, counterText: ''),
                      onSubmitted: (_) => _save(),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 22),
              Text('Colour', style: text.titleSmall),
              const SizedBox(height: 10),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  for (final hex in subjectColors)
                    Semantics(
                      button: true,
                      selected: hex == _color,
                      label: 'Colour $hex',
                      child: InkWell(
                        onTap: () => setState(() => _color = hex),
                        customBorder: const CircleBorder(),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 150),
                          width: 34,
                          height: 34,
                          decoration: BoxDecoration(
                            color: hexColor(hex),
                            shape: BoxShape.circle,
                            border: Border.all(color: hex == _color ? a.textPrimary : Colors.transparent, width: 3),
                          ),
                          child: hex == _color ? const Icon(Icons.check_rounded, size: 18, color: Colors.white) : null,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 22),
              Text('Icon', style: text.titleSmall),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final entry in subjectIcons.entries)
                    Tooltip(
                      message: entry.key,
                      child: InkWell(
                        onTap: () => setState(() => _icon = entry.key),
                        borderRadius: BorderRadius.circular(12),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 150),
                          width: 42,
                          height: 42,
                          decoration: BoxDecoration(
                            color: entry.key == _icon ? color.withValues(alpha: 0.22) : a.glass,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: entry.key == _icon ? color : a.glassBorder, width: entry.key == _icon ? 2 : 1),
                          ),
                          child: Icon(entry.value, size: 20, color: entry.key == _icon ? color : a.textSecondary),
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
      actionsPadding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
      actions: [
        TextButton(onPressed: _saving ? null : () => Navigator.pop(context), child: const Text('Cancel')),
        PrimaryButton(
          label: widget.subject == null ? 'Create subject' : 'Save',
          compact: true,
          loading: _saving,
          onPressed: _save,
        ),
      ],
    );
  }
}

/// Bottom sheet to pick a subject (or none). Returns `(picked, subjectId)`.
Future<(bool, int?)> pickSubject(BuildContext context, {int? current}) async {
  final result = await showModalBottomSheet<(bool, int?)>(
    context: context,
    isScrollControlled: true,
    builder: (ctx) {
      final store = ctx.watch<NotesStore>();
      final a = ctx.aurora;
      Widget option({required Widget leading, required String label, required int? id}) => ListTile(
            leading: leading,
            title: Text(label, style: TextStyle(color: a.textPrimary, fontWeight: FontWeight.w600)),
            trailing: id == current ? Icon(Icons.check_rounded, color: a.accent) : null,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            onTap: () => Navigator.pop(ctx, (true, id)),
          );
      return SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(ctx).height * 0.7),
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 0, 8, 12),
                child: Text('Move to subject', style: Theme.of(ctx).textTheme.titleLarge),
              ),
              option(
                leading: SubjectBadge(color: a.textMuted, icon: Icons.inbox_rounded, size: 36),
                label: 'No subject',
                id: null,
              ),
              for (final s in store.subjects)
                option(leading: SubjectBadge(color: hexColor(s.color), icon: subjectIcon(s.icon), size: 36), label: s.name, id: s.id),
              const SizedBox(height: 8),
              ListTile(
                leading: Icon(Icons.add_rounded, color: a.accent),
                title: Text('New subject', style: TextStyle(color: a.accent, fontWeight: FontWeight.w600)),
                onTap: () async {
                  final id = await showSubjectEditor(ctx);
                  if (id != null && ctx.mounted) Navigator.pop(ctx, (true, id));
                },
              ),
            ],
          ),
        ),
      );
    },
  );
  return result ?? (false, current);
}

/// Confirm and delete a subject (notes are kept).
Future<void> deleteSubjectFlow(BuildContext context, Subject subject) async {
  final ok = await confirmDialog(
    context,
    title: 'Delete "${subject.name}"?',
    message: subject.noteCount == 0
        ? 'This subject is empty.'
        : 'Its ${subject.noteCount} note${subject.noteCount == 1 ? '' : 's'} will be kept and moved to "No subject".',
    confirmLabel: 'Delete subject',
    destructive: true,
    icon: Icons.delete_outline_rounded,
  );
  if (!ok || !context.mounted) return;
  try {
    await context.read<NotesStore>().deleteSubject(subject);
    if (context.mounted) showToast(context, 'Subject deleted');
  } on ApiException catch (e) {
    if (context.mounted) showToast(context, e.message, type: ToastType.error);
  }
}
