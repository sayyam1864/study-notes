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
import '../../widgets/rich_text.dart';
import '../not_found_screen.dart';

/// Read-only view of a note someone shared with the user.
class SharedNoteScreen extends StatefulWidget {
  const SharedNoteScreen({super.key, required this.noteId});

  final int noteId;

  @override
  State<SharedNoteScreen> createState() => _SharedNoteScreenState();
}

class _SharedNoteScreenState extends State<SharedNoteScreen> {
  bool _notFound = false;
  String? _error;
  bool _copying = false;

  @override
  void initState() {
    super.initState();
    _fetch(); // always refresh: the owner may have edited it since
  }

  Future<void> _fetch() async {
    try {
      await context.read<NotesStore>().fetchShared(widget.noteId);
      if (mounted) setState(() => _error = null);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => e.statusCode == 404 ? _notFound = true : _error = e.message);
    }
  }

  void _back() => context.canPop() ? context.pop() : context.go('/shared');

  Future<void> _copy(SharedNote note) async {
    setState(() => _copying = true);
    try {
      final copy = await context.read<NotesStore>().duplicate(note.id);
      if (!mounted) return;
      showToast(
        context,
        'Saved to your notes',
        action: SnackBarAction(label: 'Open', onPressed: () => context.go('/notes/${copy.id}')),
      );
    } on ApiException catch (e) {
      if (mounted) showToast(context, e.message, type: ToastType.error);
    } finally {
      if (mounted) setState(() => _copying = false);
    }
  }

  Future<void> _remove(SharedNote note) async {
    final ok = await confirmDialog(
      context,
      title: 'Remove from shared?',
      message: '"${note.title}" will disappear from your shared notes. ${note.sharedByName} keeps the original.',
      confirmLabel: 'Remove',
      destructive: true,
    );
    if (!ok || !mounted) return;
    try {
      await context.read<NotesStore>().leaveShared(note.id);
      if (mounted) {
        showToast(context, 'Removed from your shared notes');
        _back();
      }
    } on ApiException catch (e) {
      if (mounted) showToast(context, e.message, type: ToastType.error);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_notFound) {
      return const NotFoundScreen(title: 'Note unavailable', message: 'The owner may have deleted it or stopped sharing it with you.');
    }
    final note = context.select<NotesStore, SharedNote?>((s) => s.sharedById(widget.noteId));
    if (note == null) {
      return Scaffold(
          body: _error != null ? ErrorState(message: _error!, onRetry: _fetch) : const Center(child: CircularProgressIndicator()));
    }
    final a = context.aurora;
    final text = Theme.of(context).textTheme;
    final mobile = Breakpoints.isMobile(context);

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: EdgeInsets.fromLTRB(mobile ? 12 : 20, 10, mobile ? 12 : 20, 10),
              child: Row(
                children: [
                  GlassIconButton(icon: Icons.arrow_back_rounded, tooltip: 'Back', onPressed: _back),
                  const Spacer(),
                  GlassIconButton(icon: Icons.remove_circle_outline_rounded, tooltip: 'Remove from shared', onPressed: () => _remove(note)),
                  const SizedBox(width: 10),
                  PrimaryButton(
                    label: mobile ? 'Save copy' : 'Save to my notes',
                    icon: Icons.download_done_rounded,
                    compact: true,
                    loading: _copying,
                    onPressed: () => _copy(note),
                  ),
                ],
              ),
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: EdgeInsets.fromLTRB(mobile ? 16 : 28, 8, mobile ? 16 : 28, 48),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 860),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        GlassPanel(
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                          radius: 16,
                          tint: a.accent2,
                          child: Row(
                            children: [
                              UserAvatar(initials: initialsOf(note.sharedByName), size: 36),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text('Shared by ${note.sharedByName}',
                                        style: TextStyle(color: a.textPrimary, fontWeight: FontWeight.w700)),
                                    Text('${note.sharedByEmail} · ${relativeDate(note.sharedAt)}', style: text.bodySmall),
                                  ],
                                ),
                              ),
                              Tooltip(
                                message: 'Read-only. Save a copy to edit it.',
                                child: GlassPill(label: 'Read-only', icon: Icons.visibility_rounded, color: a.accent2, dense: true),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 22),
                        SelectableText(note.title, style: mobile ? text.headlineMedium : text.headlineLarge),
                        const SizedBox(height: 8),
                        Text('Last updated ${relativeDate(note.updatedAt).toLowerCase()}', style: text.bodySmall),
                        const SizedBox(height: 22),
                        GlassPanel(
                          padding: EdgeInsets.all(mobile ? 18 : 28),
                          child: RichNoteView(delta: note.contentDelta, plainText: note.content),
                        ),
                        if (note.files.isNotEmpty) ...[
                          const SizedBox(height: 28),
                          Text('Attachments', style: text.titleMedium),
                          const SizedBox(height: 12),
                          AttachmentGallery(files: note.files),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
