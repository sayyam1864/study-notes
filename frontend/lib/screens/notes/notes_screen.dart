import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../core/format.dart';
import '../../models/models.dart';
import '../../state/auth_provider.dart';
import '../../state/note_filters.dart';
import '../../state/notes_store.dart';
import '../../state/settings_provider.dart';
import '../../theme/app_theme.dart';
import '../../ui.dart';
import '../../widgets/app_shell.dart';
import '../../widgets/buttons.dart';
import '../../widgets/feedback.dart';
import '../../widgets/glass.dart';
import '../../widgets/note_card.dart';
import '../../widgets/subject_widgets.dart';

/// "Notes" and "Favourites" tabs.
class NotesScreen extends StatefulWidget {
  const NotesScreen({super.key, required this.favoritesOnly, this.subjectFilter});

  final bool favoritesOnly;

  /// Subject from the URL (`?subject=3` or `?subject=none`), Notes tab only.
  final String? subjectFilter;

  @override
  State<NotesScreen> createState() => _NotesScreenState();
}

class _NotesScreenState extends State<NotesScreen> {
  final _search = TextEditingController();
  // Both tabs stay mounted in the shell, so only the Notes tab may use the
  // global search node (a FocusNode can't be attached to two fields).
  final _localFocus = FocusNode(debugLabel: 'favourites-search');
  String _query = '';
  DateFilter _date = DateFilter.any;
  DateTimeRange? _range;

  /// Favourites filters subjects locally; Notes keeps it in the URL so it's
  /// linkable and works with the browser's back button.
  SubjectSelection _localSubject = const AllSubjects();

  SubjectSelection get _subject => widget.favoritesOnly ? _localSubject : SubjectSelection.parse(widget.subjectFilter);

  void _selectSubject(SubjectSelection s) {
    if (widget.favoritesOnly) {
      setState(() => _localSubject = s);
    } else {
      context.go(s.query == null ? '/notes' : '/notes?subject=${s.query}');
    }
  }

  @override
  void dispose() {
    _search.dispose();
    _localFocus.dispose();
    super.dispose();
  }

  bool get _hasFilters => _query.isNotEmpty || _date != DateFilter.any || _subject is! AllSubjects;

  void _clearFilters() {
    _search.clear();
    setState(() {
      _query = '';
      _date = DateFilter.any;
      _range = null;
    });
    _selectSubject(const AllSubjects());
  }

  Future<void> _pickDate(DateFilter f) async {
    if (f != DateFilter.custom) {
      setState(() {
        _date = f;
        _range = null;
      });
      return;
    }
    final now = DateTime.now();
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: now,
      initialDateRange: _range ?? DateTimeRange(start: now.subtract(const Duration(days: 7)), end: now),
    );
    if (picked != null) {
      setState(() {
        _date = DateFilter.custom;
        _range = picked;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<NotesStore>();
    final settings = context.watch<SettingsProvider>();
    final subject = _subject;

    final visible = filterNotes(
      store.notes,
      query: _query,
      subject: subject,
      favoritesOnly: widget.favoritesOnly,
      date: _date,
      rangeStart: _range?.start,
      rangeEnd: _range?.end,
      sort: settings.sort,
    );

    return PageBody(
      child: RefreshIndicator(
        onRefresh: store.loadAll,
        child: CustomScrollView(
          slivers: [
            SliverToBoxAdapter(child: _header(context, store, subject)),
            if (!widget.favoritesOnly && subject is AllSubjects && _query.isEmpty && store.loaded)
              SliverToBoxAdapter(child: _StatsRow(store: store)),
            SliverToBoxAdapter(child: _toolbar(context, settings)),
            SliverToBoxAdapter(child: _subjectChips(context, store, subject)),
            if (_date != DateFilter.any) SliverToBoxAdapter(child: _activeDateChip(context)),
            const SliverToBoxAdapter(child: SizedBox(height: 16)),
            ..._content(context, store, settings, visible),
            SliverToBoxAdapter(child: SizedBox(height: bottomNavClearance(context))),
          ],
        ),
      ),
    );
  }

  Widget _header(BuildContext context, NotesStore store, SubjectSelection subject) {
    final name = context.select<AuthProvider, String>((a) => a.user?.displayName ?? '');
    if (widget.favoritesOnly) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 20),
        child: PageHeader(title: 'Favourites', subtitle: '${plural(store.favoriteCount, 'starred note')} for quick access'),
      );
    }
    if (subject case OneSubject(:final id)) {
      final s = store.subjectById(id);
      if (s != null) {
        return Padding(
          padding: const EdgeInsets.only(bottom: 20),
          child: Row(
            children: [
              SubjectBadge(color: hexColor(s.color), icon: subjectIcon(s.icon), size: 52),
              const SizedBox(width: 16),
              Expanded(child: PageHeader(title: s.name, subtitle: plural(s.noteCount, 'note'))),
              const SizedBox(width: 8),
              GlassIconButton(icon: Icons.edit_outlined, tooltip: 'Edit subject', onPressed: () => showSubjectEditor(context, subject: s)),
              const SizedBox(width: 8),
              GlassIconButton(
                icon: Icons.delete_outline_rounded,
                tooltip: 'Delete subject',
                onPressed: () async {
                  await deleteSubjectFlow(context, s);
                  if (context.mounted && store.subjectById(s.id) == null) context.go('/notes');
                },
              ),
            ],
          ),
        );
      }
    }
    if (subject is Unfiled) {
      return const Padding(
        padding: EdgeInsets.only(bottom: 20),
        child: PageHeader(title: 'No subject', subtitle: "Notes that aren't filed under a subject yet"),
      );
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: PageHeader(
        title: name.isEmpty ? 'My notes' : '${greeting()}, ${name.split(' ').first}',
        subtitle: store.loaded
            ? '${plural(store.notes.length, 'note')} across ${plural(store.subjects.length, 'subject')}'
            : 'Loading your notes…',
      ),
    );
  }

  Widget _toolbar(BuildContext context, SettingsProvider settings) {
    final a = context.aurora;
    return Row(
      children: [
        Expanded(
          child: TextField(
            controller: _search,
            focusNode: widget.favoritesOnly ? _localFocus : searchFocusNode,
            onChanged: (v) => setState(() => _query = v),
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(
              hintText: widget.favoritesOnly
                  ? 'Search favourites'
                  : (MediaQuery.sizeOf(context).width >= 720 ? 'Search notes  (Ctrl+K)' : 'Search notes'),
              prefixIcon: const Icon(Icons.search_rounded),
              suffixIcon: _query.isEmpty
                  ? null
                  : IconButton(
                      tooltip: 'Clear search',
                      icon: const Icon(Icons.close_rounded),
                      onPressed: () {
                        _search.clear();
                        setState(() => _query = '');
                      },
                    ),
              fillColor: a.glass,
            ),
          ),
        ),
        const SizedBox(width: 10),
        PopupMenuButton<Object>(
          tooltip: 'Sort and filter',
          position: PopupMenuPosition.under,
          onSelected: (v) {
            if (v is NoteSort) settings.setSort(v);
            if (v is DateFilter) _pickDate(v);
          },
          itemBuilder: (_) => [
            _menuHeader('Sort by'),
            for (final s in NoteSort.values) _checkItem(s, s.label, settings.sort == s),
            const PopupMenuDivider(),
            _menuHeader('Last edited'),
            _checkItem(DateFilter.any, 'Any time', _date == DateFilter.any),
            _checkItem(DateFilter.week, 'Past 7 days', _date == DateFilter.week),
            _checkItem(DateFilter.month, 'Past 30 days', _date == DateFilter.month),
            _checkItem(DateFilter.custom, 'Custom range…', _date == DateFilter.custom),
          ],
          child: _ToolbarButton(icon: Icons.tune_rounded, active: _date != DateFilter.any),
        ),
        const SizedBox(width: 10),
        _ToolbarButton(
          icon: settings.view == NotesView.grid ? Icons.view_agenda_outlined : Icons.grid_view_rounded,
          tooltip: settings.view == NotesView.grid ? 'Show as list' : 'Show as grid',
          onTap: () => settings.setView(settings.view == NotesView.grid ? NotesView.list : NotesView.grid),
        ),
      ],
    );
  }

  PopupMenuItem<Object> _menuHeader(String label) => PopupMenuItem(
        enabled: false,
        height: 32,
        child: Text(label.toUpperCase(),
            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 1.1, color: context.aurora.textMuted)),
      );

  PopupMenuItem<Object> _checkItem(Object value, String label, bool checked) => PopupMenuItem(
        value: value,
        child: Row(children: [
          SizedBox(width: 26, child: checked ? Icon(Icons.check_rounded, size: 18, color: context.aurora.accent) : null),
          Text(label),
        ]),
      );

  Widget _subjectChips(BuildContext context, NotesStore store, SubjectSelection selected) {
    if (store.subjects.isEmpty) {
      if (widget.favoritesOnly || !store.loaded) return const SizedBox(height: 4);
      return Padding(
        padding: const EdgeInsets.only(top: 14),
        child: Align(
          alignment: Alignment.centerLeft,
          child: ActionChip(
            avatar: const Icon(Icons.create_new_folder_outlined, size: 18),
            label: const Text('Create a subject to organise notes'),
            onPressed: () async {
              final id = await showSubjectEditor(context);
              if (id != null && context.mounted) context.go('/notes?subject=$id');
            },
          ),
        ),
      );
    }
    final a = context.aurora;
    Widget chip({required String label, required bool sel, required VoidCallback onTap, Color? color, int? count}) => Padding(
          padding: const EdgeInsets.only(right: 8),
          child: FilterChip(
            selected: sel,
            showCheckmark: false,
            onSelected: (_) => onTap(),
            avatar: color == null ? null : CircleAvatar(backgroundColor: color, radius: 5),
            label: Text(count == null ? label : '$label  $count'),
            labelStyle: TextStyle(color: sel ? a.textPrimary : a.textSecondary, fontWeight: sel ? FontWeight.w700 : FontWeight.w500),
            selectedColor: (color ?? a.accent).withValues(alpha: 0.22),
            side: BorderSide(color: sel ? (color ?? a.accent) : a.glassBorder, width: a.highContrast ? 2 : 1),
          ),
        );
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: SizedBox(
        height: 40,
        child: ListView(
          scrollDirection: Axis.horizontal,
          children: [
            chip(label: 'All', sel: selected is AllSubjects, onTap: () => _selectSubject(const AllSubjects())),
            for (final s in store.subjects)
              chip(
                label: s.name,
                color: hexColor(s.color),
                count: widget.favoritesOnly ? null : s.noteCount,
                sel: selected is OneSubject && selected.id == s.id,
                onTap: () => _selectSubject(OneSubject(s.id)),
              ),
            chip(label: 'No subject', sel: selected is Unfiled, onTap: () => _selectSubject(const Unfiled())),
          ],
        ),
      ),
    );
  }

  Widget _activeDateChip(BuildContext context) {
    final fmt = DateFormat('d MMM');
    final label = switch (_date) {
      DateFilter.week => 'Edited in the past 7 days',
      DateFilter.month => 'Edited in the past 30 days',
      DateFilter.custom when _range != null => 'Edited ${fmt.format(_range!.start)} – ${fmt.format(_range!.end)}',
      _ => '',
    };
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Align(
        alignment: Alignment.centerLeft,
        child: InputChip(
          avatar: const Icon(Icons.event_rounded, size: 16),
          label: Text(label),
          onDeleted: () => setState(() {
            _date = DateFilter.any;
            _range = null;
          }),
          deleteButtonTooltipMessage: 'Clear date filter',
        ),
      ),
    );
  }

  List<Widget> _content(BuildContext context, NotesStore store, SettingsProvider settings, List<Note> visible) {
    if (!store.loaded && store.loading) {
      return [_grid(context, settings, List.generate(6, (_) => const NoteCardSkeleton()))];
    }
    if (!store.loaded && store.error != null) {
      return [
        SliverCenterFill(trailingExtent: bottomNavClearance(context), child: ErrorState(message: store.error!, onRetry: store.loadAll))
      ];
    }
    if (visible.isEmpty) {
      final Widget empty;
      if (_hasFilters) {
        empty = EmptyState(
          icon: Icons.search_off_rounded,
          title: 'No matching notes',
          message: 'Try a different search or clear your filters.',
          action: GhostButton(label: 'Clear filters', icon: Icons.filter_alt_off_rounded, onPressed: _clearFilters),
        );
      } else if (widget.favoritesOnly) {
        empty = const EmptyState(
          icon: Icons.star_outline_rounded,
          title: 'No favourites yet',
          message: 'Tap the star on any note to keep it here for quick access.',
        );
      } else {
        empty = EmptyState(
          icon: Icons.edit_note_rounded,
          title: 'Your first note awaits',
          message: 'Capture lecture notes, summaries and ideas with rich formatting and attachments.',
          action: PrimaryButton(label: 'Write a note', icon: Icons.add_rounded, onPressed: () => context.push('/notes/new')),
        );
      }
      return [SliverCenterFill(trailingExtent: bottomNavClearance(context), child: empty)];
    }
    final compact = settings.view == NotesView.list;
    return [
      _grid(context, settings, [for (final n in visible) NoteCard(key: ValueKey(n.id), note: n, compact: compact)]),
    ];
  }

  /// Masonry-style grid: cards are dealt into columns so heights can vary.
  Widget _grid(BuildContext context, SettingsProvider settings, List<Widget> cards) {
    return SliverLayoutBuilder(builder: (context, constraints) {
      final w = constraints.crossAxisExtent;
      final cols = settings.view == NotesView.list ? 1 : (w >= 1050 ? 3 : (w >= 640 ? 2 : 1));
      if (cols == 1) {
        return SliverList.separated(
          itemCount: cards.length,
          itemBuilder: (_, i) => cards[i],
          separatorBuilder: (_, __) => const SizedBox(height: 14),
        );
      }
      final columns = List.generate(cols, (_) => <Widget>[]);
      for (var i = 0; i < cards.length; i++) {
        columns[i % cols].add(Padding(padding: const EdgeInsets.only(bottom: 16), child: cards[i]));
      }
      return SliverToBoxAdapter(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (var c = 0; c < cols; c++) ...[
              Expanded(child: Column(children: columns[c])),
              if (c < cols - 1) const SizedBox(width: 16),
            ],
          ],
        ),
      );
    });
  }
}

class _ToolbarButton extends StatelessWidget {
  const _ToolbarButton({required this.icon, this.onTap, this.tooltip, this.active = false});

  final IconData icon;
  final VoidCallback? onTap;
  final String? tooltip;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final a = context.aurora;
    final box = Container(
      width: 54,
      height: 54,
      decoration: BoxDecoration(
        color: active ? a.accent.withValues(alpha: 0.18) : a.glass,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: active ? a.accent : a.glassBorder, width: a.highContrast ? 2 : 1),
      ),
      child: Icon(icon, color: active ? a.accent : a.textSecondary),
    );
    if (onTap == null) return box;
    return Tooltip(
      message: tooltip ?? '',
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(onTap: onTap, borderRadius: BorderRadius.circular(14), child: box),
      ),
    );
  }
}

class _StatsRow extends StatelessWidget {
  const _StatsRow({required this.store});

  final NotesStore store;

  @override
  Widget build(BuildContext context) {
    final a = context.aurora;
    final weekAgo = DateTime.now().subtract(const Duration(days: 7));
    final thisWeek = store.notes.where((n) => n.updatedAt.isAfter(weekAgo)).length;
    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: LayoutBuilder(builder: (context, c) {
        final cols = c.maxWidth >= 760 ? 4 : 2;
        final w = (c.maxWidth - 12 * (cols - 1)) / cols;
        final narrow = w < 220;
        final stats = [
          (Icons.sticky_note_2_rounded, 'Notes', '${store.notes.length}', a.accent, '/notes'),
          (Icons.bolt_rounded, narrow ? 'This week' : 'Edited this week', '$thisWeek', a.accent2, null),
          (Icons.folder_rounded, 'Subjects', '${store.subjects.length}', const Color(0xFF22C55E), '/subjects'),
          (Icons.people_rounded, narrow ? 'Shared' : 'Shared with you', '${store.shared.length}', const Color(0xFFF97316), '/shared'),
        ];
        return Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            for (final (icon, label, value, color, route) in stats)
              SizedBox(
                width: w,
                child: GlassPanel(
                  padding: EdgeInsets.all(narrow ? 12 : 16),
                  radius: 18,
                  onTap: route == null ? null : () => context.go(route),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(9),
                        decoration: BoxDecoration(color: color.withValues(alpha: 0.16), borderRadius: BorderRadius.circular(12)),
                        child: Icon(icon, color: color, size: 20),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(value, style: Theme.of(context).textTheme.titleLarge),
                            Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: Theme.of(context).textTheme.bodySmall),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        );
      }),
    );
  }
}
