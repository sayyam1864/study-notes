import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../core/format.dart';
import '../models/models.dart';
import '../state/notes_store.dart';
import '../theme/app_theme.dart';
import '../ui.dart';
import 'glass.dart';
import 'note_actions.dart';
import 'subject_widgets.dart';

enum _Menu { edit, move, share, duplicate, delete }

class NoteCard extends StatelessWidget {
  const NoteCard({super.key, required this.note, this.compact = false});

  final Note note;

  /// List layout: single row, shorter preview.
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final a = context.aurora;
    final text = Theme.of(context).textTheme;
    final subject = context.select<NotesStore, Subject?>((s) => s.subjectById(note.subjectId));
    final tint = subject == null ? null : hexColor(subject.color);
    final images = note.files.where((f) => f.isImage).length;
    final pdfs = note.files.length - images;

    return GlassPanel(
      tint: tint,
      padding: const EdgeInsets.fromLTRB(18, 16, 10, 14),
      onTap: () => context.push('/notes/${note.id}'),
      onLongPress: () => _showMenuSheet(context),
      semanticLabel: 'Note: ${note.title}',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Expanded(
                child: subject != null
                    ? Align(alignment: Alignment.centerLeft, child: SubjectPill(subject: subject, dense: true))
                    : Text(relativeDate(note.updatedAt), style: text.bodySmall),
              ),
              _FavoriteButton(note: note),
              _menuButton(context),
            ],
          ),
          const SizedBox(height: 8),
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: Text(
              note.title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: text.titleMedium?.copyWith(fontSize: 17),
            ),
          ),
          if (note.content.trim().isNotEmpty) ...[
            const SizedBox(height: 6),
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: Text(
                note.content.trim().replaceAll(RegExp(r'\n{2,}'), '\n'),
                maxLines: compact ? 2 : 4,
                overflow: TextOverflow.ellipsis,
                style: text.bodyMedium,
              ),
            ),
          ],
          const SizedBox(height: 14),
          Wrap(
            spacing: 14,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              if (subject != null) _Meta(icon: Icons.schedule_rounded, label: relativeDate(note.updatedAt)),
              if (images > 0) _Meta(icon: Icons.image_outlined, label: '$images'),
              if (pdfs > 0) _Meta(icon: Icons.picture_as_pdf_outlined, label: '$pdfs'),
              if (note.shareCount > 0) _Meta(icon: Icons.group_outlined, label: 'Shared', color: a.accent2),
              if (note.wordCount > 0) _Meta(icon: Icons.notes_rounded, label: plural(note.wordCount, 'word')),
            ],
          ),
        ],
      ),
    );
  }

  Widget _menuButton(BuildContext context) {
    final a = context.aurora;
    return PopupMenuButton<_Menu>(
      tooltip: 'More actions',
      icon: Icon(Icons.more_horiz_rounded, color: a.textMuted),
      onSelected: (v) => _handle(context, v),
      itemBuilder: (_) => _items(a),
    );
  }

  List<PopupMenuEntry<_Menu>> _items(Aurora a) => [
        _item(_Menu.edit, Icons.edit_outlined, 'Edit'),
        _item(_Menu.move, Icons.drive_file_move_outline, 'Move to subject'),
        _item(_Menu.share, Icons.person_add_alt_rounded, 'Share'),
        _item(_Menu.duplicate, Icons.copy_all_rounded, 'Duplicate'),
        const PopupMenuDivider(),
        _item(_Menu.delete, Icons.delete_outline_rounded, 'Delete', color: a.danger),
      ];

  PopupMenuItem<_Menu> _item(_Menu value, IconData icon, String label, {Color? color}) => PopupMenuItem(
        value: value,
        child: Row(children: [
          Icon(icon, size: 20, color: color),
          const SizedBox(width: 12),
          Text(label, style: TextStyle(color: color)),
        ]),
      );

  void _handle(BuildContext context, _Menu action) {
    switch (action) {
      case _Menu.edit:
        context.push('/notes/${note.id}/edit');
      case _Menu.move:
        NoteActions.move(context, note);
      case _Menu.share:
        NoteActions.share(context, note);
      case _Menu.duplicate:
        NoteActions.duplicate(context, note);
      case _Menu.delete:
        NoteActions.delete(context, note);
    }
  }

  Future<void> _showMenuSheet(BuildContext context) async {
    final a = context.aurora;
    final picked = await showModalBottomSheet<_Menu>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
                child: Text(note.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: Theme.of(ctx).textTheme.titleMedium),
              ),
              for (final entry in _items(a).whereType<PopupMenuItem<_Menu>>())
                ListTile(
                  title: entry.child,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  onTap: () => Navigator.pop(ctx, entry.value),
                ),
            ],
          ),
        ),
      ),
    );
    if (picked != null && context.mounted) _handle(context, picked);
  }
}

class _FavoriteButton extends StatelessWidget {
  const _FavoriteButton({required this.note});

  final Note note;

  @override
  Widget build(BuildContext context) {
    final a = context.aurora;
    final fav = note.isFavorite;
    return IconButton(
      tooltip: fav ? 'Remove from favourites' : 'Add to favourites',
      onPressed: () => NoteActions.toggleFavorite(context, note),
      icon: AnimatedSwitcher(
        duration: const Duration(milliseconds: 200),
        transitionBuilder: (c, anim) => ScaleTransition(scale: anim, child: c),
        child: Icon(
          fav ? Icons.star_rounded : Icons.star_outline_rounded,
          key: ValueKey(fav),
          color: fav ? a.warning : a.textMuted,
        ),
      ),
    );
  }
}

class _Meta extends StatelessWidget {
  const _Meta({required this.icon, required this.label, this.color});

  final IconData icon;
  final String label;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final a = context.aurora;
    final c = color ?? a.textMuted;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: c),
        const SizedBox(width: 4),
        Text(label, style: TextStyle(color: c, fontSize: 12.5, fontWeight: FontWeight.w500)),
      ],
    );
  }
}
