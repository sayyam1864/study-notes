import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../core/api_client.dart';
import '../models/models.dart';
import '../state/notes_store.dart';
import '../theme/app_theme.dart';
import '../ui.dart';
import 'buttons.dart';
import 'feedback.dart';
import 'subject_widgets.dart';

/// Actions shared by the note card menu and the note detail screen.
class NoteActions {
  static Future<void> toggleFavorite(BuildContext context, Note note) async {
    try {
      await context.read<NotesStore>().toggleFavorite(note);
    } on ApiException catch (e) {
      if (context.mounted) showToast(context, e.message, type: ToastType.error);
    }
  }

  static Future<void> move(BuildContext context, Note note) async {
    final (picked, subjectId) = await pickSubject(context, current: note.subjectId);
    if (!picked || subjectId == note.subjectId || !context.mounted) return;
    final store = context.read<NotesStore>();
    try {
      await store.moveToSubject(note, subjectId);
      if (context.mounted) {
        final name = store.subjectById(subjectId)?.name;
        showToast(context, name == null ? 'Removed from subject' : 'Moved to $name');
      }
    } on ApiException catch (e) {
      if (context.mounted) showToast(context, e.message, type: ToastType.error);
    }
  }

  static Future<void> duplicate(BuildContext context, Note note) async {
    try {
      final copy = await context.read<NotesStore>().duplicate(note.id);
      if (context.mounted) {
        showToast(
          context,
          'Duplicated "${note.title}"',
          action: SnackBarAction(label: 'Open', onPressed: () => context.push('/notes/${copy.id}')),
        );
      }
    } on ApiException catch (e) {
      if (context.mounted) showToast(context, e.message, type: ToastType.error);
    }
  }

  /// Returns true if the note was deleted.
  static Future<bool> delete(BuildContext context, Note note) async {
    final ok = await confirmDialog(
      context,
      title: 'Delete this note?',
      message: '"${note.title}" and its attachments will be permanently deleted'
          '${note.shareCount > 0 ? ', and people you shared it with will lose access' : ''}.',
      confirmLabel: 'Delete',
      destructive: true,
      icon: Icons.delete_outline_rounded,
    );
    if (!ok || !context.mounted) return false;
    try {
      await context.read<NotesStore>().deleteNote(note);
      if (context.mounted) showToast(context, 'Note deleted');
      return true;
    } on ApiException catch (e) {
      if (context.mounted) showToast(context, e.message, type: ToastType.error);
      return false;
    }
  }

  static Future<void> share(BuildContext context, Note note) =>
      showDialog(context: context, builder: (_) => _ShareDialog(note: note));
}

class _ShareDialog extends StatefulWidget {
  const _ShareDialog({required this.note});

  final Note note;

  @override
  State<_ShareDialog> createState() => _ShareDialogState();
}

class _ShareDialogState extends State<_ShareDialog> {
  final _input = TextEditingController();
  final _emails = <String>[];
  List<ShareRecipient>? _recipients;
  String? _error;
  bool _sending = false;

  static final _emailRe = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

  @override
  void initState() {
    super.initState();
    _loadRecipients();
  }

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  Future<void> _loadRecipients() async {
    try {
      final list = await context.read<NotesStore>().recipients(widget.note.id);
      if (mounted) setState(() => _recipients = list);
    } on ApiException {
      if (mounted) setState(() => _recipients = const []);
    }
  }

  /// Turn typed text into chips; returns false if something was invalid.
  bool _commitInput() {
    final parts = _input.text.split(RegExp(r'[,;\s]+')).map((e) => e.trim().toLowerCase()).where((e) => e.isNotEmpty);
    for (final email in parts) {
      if (!_emailRe.hasMatch(email)) {
        setState(() => _error = '"$email" isn\'t a valid email address.');
        return false;
      }
      if (!_emails.contains(email)) _emails.add(email);
    }
    _input.clear();
    setState(() => _error = null);
    return true;
  }

  Future<void> _send() async {
    if (!_commitInput()) return;
    if (_emails.isEmpty) {
      setState(() => _error = 'Add at least one email address.');
      return;
    }
    setState(() => _sending = true);
    try {
      final msg = await context.read<NotesStore>().share(widget.note, List.of(_emails));
      if (!mounted) return;
      showToast(context, msg);
      Navigator.pop(context);
    } on ApiException catch (e) {
      setState(() {
        _error = e.message;
        _sending = false;
      });
    }
  }

  Future<void> _revoke(ShareRecipient r) async {
    try {
      await context.read<NotesStore>().revokeShare(widget.note.id, r.userId);
      setState(() => _recipients = _recipients?.where((x) => x.userId != r.userId).toList());
      if (mounted) showToast(context, 'Removed access for ${r.displayName}');
    } on ApiException catch (e) {
      if (mounted) showToast(context, e.message, type: ToastType.error);
    }
  }

  @override
  Widget build(BuildContext context) {
    final a = context.aurora;
    final text = Theme.of(context).textTheme;
    return AlertDialog(
      title: const Text('Share note'),
      content: SizedBox(
        width: 440,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('People you add can read this note and save a copy to their own notes. They need a Study Notes account.',
                  style: text.bodyMedium),
              const SizedBox(height: 16),
              TextField(
                controller: _input,
                autofocus: true,
                keyboardType: TextInputType.emailAddress,
                decoration: InputDecoration(
                  hintText: 'classmate@university.edu',
                  prefixIcon: const Icon(Icons.alternate_email_rounded),
                  errorText: _error,
                  errorMaxLines: 3,
                  suffixIcon: IconButton(
                    tooltip: 'Add',
                    icon: const Icon(Icons.add_rounded),
                    onPressed: _commitInput,
                  ),
                ),
                onChanged: (v) {
                  if (v.endsWith(',') || v.endsWith(' ') || v.endsWith(';')) _commitInput();
                },
                onSubmitted: (_) => _emails.isNotEmpty && _input.text.trim().isEmpty ? _send() : _commitInput(),
              ),
              if (_emails.isNotEmpty) ...[
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final e in _emails)
                      InputChip(
                        label: Text(e),
                        onDeleted: () => setState(() => _emails.remove(e)),
                        deleteButtonTooltipMessage: 'Remove $e',
                      ),
                  ],
                ),
              ],
              const SizedBox(height: 20),
              Text('Who has access', style: text.titleSmall),
              const SizedBox(height: 8),
              if (_recipients == null)
                const Padding(padding: EdgeInsets.all(12), child: LinearProgressIndicator())
              else if (_recipients!.isEmpty)
                Text('Only you.', style: text.bodySmall)
              else
                for (final r in _recipients!)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    dense: true,
                    leading: CircleAvatar(
                      backgroundColor: a.accent.withValues(alpha: 0.2),
                      child: Text(initialsOf(r.displayName), style: TextStyle(color: a.accent, fontWeight: FontWeight.w700, fontSize: 13)),
                    ),
                    title: Text(r.displayName, style: TextStyle(color: a.textPrimary, fontWeight: FontWeight.w600)),
                    subtitle: Text(r.email, style: text.bodySmall),
                    trailing: TextButton(onPressed: () => _revoke(r), child: Text('Remove', style: TextStyle(color: a.danger))),
                  ),
            ],
          ),
        ),
      ),
      actionsPadding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Close')),
        PrimaryButton(label: 'Share', icon: Icons.send_rounded, compact: true, loading: _sending, onPressed: _send),
      ],
    );
  }
}
