import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/api_client.dart';
import '../../core/format.dart';
import '../../models/models.dart';
import '../../state/notes_store.dart';
import '../../theme/app_theme.dart';
import '../../ui.dart';
import '../../widgets/app_shell.dart';
import '../../widgets/attachments.dart';
import '../../widgets/buttons.dart';
import '../../widgets/feedback.dart';
import '../../widgets/glass.dart';
import '../../widgets/note_actions.dart';
import '../../widgets/rich_text.dart';
import '../../widgets/subject_widgets.dart';
import '../not_found_screen.dart';

/// Reading view for one of the user's notes.
class NoteDetailScreen extends StatefulWidget {
  const NoteDetailScreen({super.key, required this.noteId});

  final int noteId;

  @override
  State<NoteDetailScreen> createState() => _NoteDetailScreenState();
}

class _NoteDetailScreenState extends State<NoteDetailScreen> {
  String? _error;
  bool _fetching = false;

  @override
  void initState() {
    super.initState();
    // Deep link / page refresh: the list may not be loaded yet.
    if (context.read<NotesStore>().noteById(widget.noteId) == null) _fetch();
  }

  Future<void> _fetch() async {
    setState(() {
      _fetching = true;
      _error = null;
    });
    try {
      await context.read<NotesStore>().fetchNote(widget.noteId);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.statusCode == 404 || e.statusCode == 403 ? '404' : e.message);
    } finally {
      if (mounted) setState(() => _fetching = false);
    }
  }

  void _back() => context.canPop() ? context.pop() : context.go('/notes');

  @override
  Widget build(BuildContext context) {
    final note = context.select<NotesStore, Note?>((s) => s.noteById(widget.noteId));
    if (note == null) {
      if (_error == '404') {
        return const NotFoundScreen(title: 'Note not found', message: 'It may have been deleted, or it belongs to someone else.');
      }
      return Scaffold(
        body: _error != null
            ? ErrorState(message: _error!, onRetry: _fetch)
            : Center(child: _fetching ? const CircularProgressIndicator() : const SizedBox()),
      );
    }

    final subject = context.select<NotesStore, Subject?>((s) => s.subjectById(note.subjectId));
    final a = context.aurora;
    final text = Theme.of(context).textTheme;
    final mobile = Breakpoints.isMobile(context);

    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.keyE, control: true): () => context.push('/notes/${note.id}/edit'),
        const SingleActivator(LogicalKeyboardKey.escape): _back,
      },
      child: Focus(
        autofocus: true,
        child: Scaffold(
          body: SafeArea(
            child: Column(
              children: [
                _TopBar(note: note, onBack: _back),
                Expanded(
                  child: SingleChildScrollView(
                    padding: EdgeInsets.fromLTRB(mobile ? 16 : 28, 8, mobile ? 16 : 28, 48),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 860),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            if (subject != null)
                              Align(
                                alignment: Alignment.centerLeft,
                                child: InkWell(
                                  borderRadius: BorderRadius.circular(99),
                                  onTap: () => context.go('/notes?subject=${subject.id}'),
                                  child: SubjectPill(subject: subject),
                                ),
                              ),
                            const SizedBox(height: 14),
                            SelectableText(note.title, style: mobile ? text.headlineMedium : text.headlineLarge),
                            const SizedBox(height: 12),
                            Wrap(
                              spacing: 16,
                              runSpacing: 6,
                              children: [
                                _Info(
                                    icon: Icons.edit_calendar_rounded,
                                    text: 'Edited ${relativeDate(note.updatedAt).toLowerCase()}',
                                    tooltip: fullDate(note.updatedAt)),
                                _Info(icon: Icons.notes_rounded, text: plural(note.wordCount, 'word')),
                                _Info(icon: Icons.timer_outlined, text: '${note.readingMinutes} min read'),
                                if (note.shareCount > 0)
                                  _Info(
                                      icon: Icons.group_rounded,
                                      text: 'Shared with ${plural(note.shareCount, 'person', 'people')}',
                                      color: a.accent2),
                              ],
                            ),
                            const SizedBox(height: 24),
                            GlassPanel(
                              padding: EdgeInsets.all(mobile ? 18 : 28),
                              child: note.content.trim().isEmpty && (note.contentDelta == null)
                                  ? Text('This note has no text yet.', style: text.bodyMedium?.copyWith(fontStyle: FontStyle.italic))
                                  : RichNoteView(delta: note.contentDelta, plainText: note.content),
                            ),
                            if (note.files.isNotEmpty) ...[
                              const SizedBox(height: 28),
                              Text('Attachments', style: text.titleMedium),
                              const SizedBox(height: 12),
                              AttachmentGallery(files: note.files),
                            ],
                            const SizedBox(height: 20),
                            Text('Created ${fullDate(note.createdAt)}', style: text.bodySmall, textAlign: TextAlign.center),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _TopBar extends StatelessWidget {
  const _TopBar({required this.note, required this.onBack});

  final Note note;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    final a = context.aurora;
    final mobile = Breakpoints.isMobile(context);
    return Padding(
      padding: EdgeInsets.fromLTRB(mobile ? 12 : 20, 10, mobile ? 12 : 20, 10),
      child: Row(
        children: [
          GlassIconButton(icon: Icons.arrow_back_rounded, tooltip: 'Back', onPressed: onBack),
          const Spacer(),
          GlassIconButton(
            icon: note.isFavorite ? Icons.star_rounded : Icons.star_outline_rounded,
            tooltip: note.isFavorite ? 'Remove from favourites' : 'Add to favourites',
            color: note.isFavorite ? a.warning : null,
            active: note.isFavorite,
            onPressed: () => NoteActions.toggleFavorite(context, note),
          ),
          const SizedBox(width: 8),
          GlassIconButton(icon: Icons.person_add_alt_rounded, tooltip: 'Share', onPressed: () => NoteActions.share(context, note)),
          const SizedBox(width: 8),
          PopupMenuButton<String>(
            tooltip: 'More actions',
            position: PopupMenuPosition.under,
            onSelected: (v) async {
              switch (v) {
                case 'move':
                  NoteActions.move(context, note);
                case 'duplicate':
                  NoteActions.duplicate(context, note);
                case 'delete':
                  if (await NoteActions.delete(context, note) && context.mounted) onBack();
              }
            },
            itemBuilder: (_) => [
              const PopupMenuItem(
                  value: 'move', child: ListTile(leading: Icon(Icons.drive_file_move_outline), title: Text('Move to subject'))),
              const PopupMenuItem(value: 'duplicate', child: ListTile(leading: Icon(Icons.copy_all_rounded), title: Text('Duplicate'))),
              PopupMenuItem(
                value: 'delete',
                child: ListTile(
                  leading: Icon(Icons.delete_outline_rounded, color: a.danger),
                  title: Text('Delete', style: TextStyle(color: a.danger)),
                ),
              ),
            ],
            child: IgnorePointer(child: GlassIconButton(icon: Icons.more_horiz_rounded, tooltip: 'More', onPressed: () {})),
          ),
          const SizedBox(width: 10),
          PrimaryButton(
            label: mobile ? 'Edit' : 'Edit note',
            icon: Icons.edit_rounded,
            compact: true,
            onPressed: () => context.push('/notes/${note.id}/edit'),
          ),
        ],
      ),
    );
  }
}

class _Info extends StatelessWidget {
  const _Info({required this.icon, required this.text, this.color, this.tooltip});

  final IconData icon;
  final String text;
  final Color? color;
  final String? tooltip;

  @override
  Widget build(BuildContext context) {
    final a = context.aurora;
    final c = color ?? a.textMuted;
    final row = Row(mainAxisSize: MainAxisSize.min, children: [
      Icon(icon, size: 15, color: c),
      const SizedBox(width: 6),
      Text(text, style: TextStyle(color: c, fontSize: 13, fontWeight: FontWeight.w500)),
    ]);
    return tooltip == null ? row : Tooltip(message: tooltip!, child: row);
  }
}
