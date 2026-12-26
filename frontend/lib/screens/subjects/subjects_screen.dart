import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/format.dart';
import '../../models/models.dart';
import '../../state/notes_store.dart';
import '../../theme/app_theme.dart';
import '../../ui.dart';
import '../../widgets/app_shell.dart';
import '../../widgets/buttons.dart';
import '../../widgets/feedback.dart';
import '../../widgets/glass.dart';
import '../../widgets/subject_widgets.dart';

class SubjectsScreen extends StatelessWidget {
  const SubjectsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final store = context.watch<NotesStore>();
    final unfiled = store.notes.where((n) => n.subjectId == null).length;
    final mobile = Breakpoints.isMobile(context);

    Future<void> create() async {
      final id = await showSubjectEditor(context);
      if (id != null && context.mounted) showToast(context, 'Subject created');
    }

    return PageBody(
      child: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 22),
              child: PageHeader(
                title: 'Subjects',
                subtitle: 'Colour-coded notebooks for each of your courses',
                actions: [
                  mobile
                      ? GlassIconButton(icon: Icons.add_rounded, tooltip: 'New subject', onPressed: create)
                      : PrimaryButton(label: 'New subject', icon: Icons.add_rounded, compact: true, onPressed: create),
                ],
              ),
            ),
          ),
          if (!store.loaded && store.loading)
            const SliverToBoxAdapter(child: LinearProgressIndicator())
          else if (store.subjects.isEmpty)
            SliverCenterFill(
              trailingExtent: bottomNavClearance(context),
              child: EmptyState(
                icon: Icons.folder_open_rounded,
                title: 'Organise by subject',
                message: 'Create a subject for each course, like "HCI", "Operating Systems" or "Linear Algebra", then file notes under it.',
                action: PrimaryButton(label: 'Create your first subject', icon: Icons.add_rounded, onPressed: create),
              ),
            )
          else
            SliverLayoutBuilder(builder: (context, c) {
              final w = c.crossAxisExtent;
              final cols = w >= 1050 ? 4 : (w >= 720 ? 3 : (w >= 420 ? 2 : 1));
              return SliverGrid(
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: cols,
                  mainAxisSpacing: 16,
                  crossAxisSpacing: 16,
                  mainAxisExtent: 176,
                ),
                delegate: SliverChildListDelegate([
                  for (final s in store.subjects) _SubjectTile(subject: s, latest: _latest(store, s.id)),
                  _UnfiledTile(count: unfiled),
                ]),
              );
            }),
          SliverToBoxAdapter(child: SizedBox(height: bottomNavClearance(context))),
        ],
      ),
    );
  }

  static Note? _latest(NotesStore store, int subjectId) {
    Note? latest;
    for (final n in store.notes) {
      if (n.subjectId == subjectId && (latest == null || n.updatedAt.isAfter(latest.updatedAt))) latest = n;
    }
    return latest;
  }
}

class _SubjectTile extends StatelessWidget {
  const _SubjectTile({required this.subject, required this.latest});

  final Subject subject;
  final Note? latest;

  @override
  Widget build(BuildContext context) {
    final color = hexColor(subject.color);
    final text = Theme.of(context).textTheme;
    return GlassPanel(
      tint: color,
      onTap: () => context.go('/notes?subject=${subject.id}'),
      semanticLabel: '${subject.name}, ${plural(subject.noteCount, 'note')}',
      padding: const EdgeInsets.fromLTRB(18, 16, 8, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SubjectBadge(color: color, icon: subjectIcon(subject.icon)),
              const Spacer(),
              PopupMenuButton<String>(
                tooltip: 'Subject actions',
                onSelected: (v) {
                  if (v == 'edit') showSubjectEditor(context, subject: subject);
                  if (v == 'delete') deleteSubjectFlow(context, subject);
                  if (v == 'new') context.push('/notes/new?subject=${subject.id}');
                },
                itemBuilder: (_) => [
                  const PopupMenuItem(value: 'new', child: ListTile(leading: Icon(Icons.note_add_outlined), title: Text('New note here'))),
                  const PopupMenuItem(value: 'edit', child: ListTile(leading: Icon(Icons.edit_outlined), title: Text('Edit subject'))),
                  PopupMenuItem(
                    value: 'delete',
                    child: ListTile(
                      leading: Icon(Icons.delete_outline_rounded, color: context.aurora.danger),
                      title: Text('Delete', style: TextStyle(color: context.aurora.danger)),
                    ),
                  ),
                ],
              ),
            ],
          ),
          const Spacer(),
          Text(subject.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: text.titleMedium?.copyWith(fontSize: 17)),
          const SizedBox(height: 4),
          Text(
            latest == null ? 'No notes yet' : '${plural(subject.noteCount, 'note')} · ${relativeDate(latest!.updatedAt)}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: text.bodySmall,
          ),
        ],
      ),
    );
  }
}

class _UnfiledTile extends StatelessWidget {
  const _UnfiledTile({required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    final a = context.aurora;
    final text = Theme.of(context).textTheme;
    return GlassPanel(
      onTap: () => context.go('/notes?subject=none'),
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SubjectBadge(color: a.textMuted, icon: Icons.inbox_rounded),
          const Spacer(),
          Text('No subject', style: text.titleMedium?.copyWith(fontSize: 17)),
          const SizedBox(height: 4),
          Text(plural(count, 'note'), style: text.bodySmall),
        ],
      ),
    );
  }
}
