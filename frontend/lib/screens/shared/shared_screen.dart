import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/format.dart';
import '../../models/models.dart';
import '../../state/notes_store.dart';
import '../../theme/app_theme.dart';
import '../../ui.dart';
import '../../widgets/app_shell.dart';
import '../../widgets/feedback.dart';
import '../../widgets/glass.dart';

class SharedScreen extends StatelessWidget {
  const SharedScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final store = context.watch<NotesStore>();
    final notes = store.shared;
    return PageBody(
      child: RefreshIndicator(
        onRefresh: store.loadShared,
        child: CustomScrollView(
          slivers: [
            const SliverToBoxAdapter(
              child: Padding(
                padding: EdgeInsets.only(bottom: 22),
                child: PageHeader(title: 'Shared with you', subtitle: 'Notes classmates and teachers have shared with you'),
              ),
            ),
            if (store.loadingShared && notes.isEmpty)
              SliverList.separated(
                itemCount: 3,
                itemBuilder: (_, __) => const NoteCardSkeleton(),
                separatorBuilder: (_, __) => const SizedBox(height: 14),
              )
            else if (notes.isEmpty)
              SliverCenterFill(
                trailingExtent: bottomNavClearance(context),
                child: const EmptyState(
                  icon: Icons.people_outline_rounded,
                  title: 'Nothing shared yet',
                  message: 'When someone shares a note with your email address, it will show up here.',
                ),
              )
            else
              SliverLayoutBuilder(builder: (context, c) {
                final cols = c.crossAxisExtent >= 900 ? 2 : 1;
                return SliverGrid(
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: cols,
                    mainAxisSpacing: 14,
                    crossAxisSpacing: 14,
                    mainAxisExtent: 196,
                  ),
                  delegate: SliverChildBuilderDelegate((_, i) => _SharedCard(note: notes[i]), childCount: notes.length),
                );
              }),
            SliverToBoxAdapter(child: SizedBox(height: bottomNavClearance(context))),
          ],
        ),
      ),
    );
  }
}

class _SharedCard extends StatelessWidget {
  const _SharedCard({required this.note});

  final SharedNote note;

  @override
  Widget build(BuildContext context) {
    final a = context.aurora;
    final text = Theme.of(context).textTheme;
    return GlassPanel(
      onTap: () => context.push('/shared/${note.id}'),
      semanticLabel: 'Shared note: ${note.title}, from ${note.sharedByName}',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              UserAvatar(initials: initialsOf(note.sharedByName), size: 34),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(note.sharedByName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: a.textPrimary, fontWeight: FontWeight.w700, fontSize: 13.5)),
                    Text('Shared ${relativeDate(note.sharedAt).toLowerCase()}', style: text.bodySmall),
                  ],
                ),
              ),
              if (note.files.isNotEmpty)
                Row(children: [
                  Icon(Icons.attach_file_rounded, size: 15, color: a.textMuted),
                  Text('${note.files.length}', style: text.bodySmall),
                ]),
            ],
          ),
          const SizedBox(height: 14),
          Text(note.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: text.titleMedium?.copyWith(fontSize: 17)),
          const SizedBox(height: 6),
          Expanded(
            child: Text(note.content.trim(), maxLines: 3, overflow: TextOverflow.ellipsis, style: text.bodyMedium),
          ),
        ],
      ),
    );
  }
}
