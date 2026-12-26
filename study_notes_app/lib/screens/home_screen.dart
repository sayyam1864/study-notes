
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../models/note_model.dart';
import '../services/api_service.dart';
import '../widgets/glassmorphic_card.dart';
import '../widgets/gradient_button.dart';
import 'add_note_screen.dart';
import 'login_screen.dart';
import 'settings_screen.dart';
import 'note_detail_screen.dart';
import 'shared_note_detail_screen.dart';

enum DateFilter { all, last7Days, last30Days, custom }
enum SortOrder { recent, oldest, alphabetical, favoritesFirst }

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen>
    with SingleTickerProviderStateMixin {
  List<NoteModel> _allMyNotes = [];
  List<NoteModel> _filteredMyNotes = [];
  List<Map<String, dynamic>> _sharedNotes = [];
  bool _loadingMyNotes = true;
  bool _loadingSharedNotes = true;
  String _search = '';
  final _searchCtrl = TextEditingController();
  int _currentTabIndex = 0;

  DateFilter _dateFilter = DateFilter.all;
  SortOrder _sortOrder = SortOrder.recent;
  DateTime? _customStartDate;
  DateTime? _customEndDate;
  final Set<int> _favoriteNoteIds = {};

  @override
  void initState() {
    super.initState();
    _fetchMyNotes();
    _fetchSharedNotes();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _fetchMyNotes() async {
    setState(() => _loadingMyNotes = true);
    try {
      final result = await ApiService.getNotes(searchQuery: _search.isEmpty ? null : _search);
      if (!mounted) return;
      if (result.ok) {
        setState(() {
          _allMyNotes = result.data!;
          _applyFiltersAndSort();
        });
      } else {
        _showError(result.error ?? 'Failed to load notes');
      }
    } finally {
      if (mounted) setState(() => _loadingMyNotes = false);
    }
  }

  Future<void> _fetchSharedNotes() async {
    setState(() => _loadingSharedNotes = true);
    try {
      final result = await ApiService.getSharedNotes();
      if (!mounted) return;
      if (result.ok) {
        setState(() => _sharedNotes = result.data!);
      } else {
        _showError(result.error ?? 'Failed to load shared notes');
      }
    } finally {
      if (mounted) setState(() => _loadingSharedNotes = false);
    }
  }

  void _applyFiltersAndSort() {
    List<NoteModel> notes = List.from(_allMyNotes);

    if (_dateFilter != DateFilter.all) {
      final now = DateTime.now();
      if (_dateFilter == DateFilter.last7Days) {
        final sevenDaysAgo = now.subtract(const Duration(days: 7));
        notes = notes.where((note) {
          final noteDate = DateTime.parse(note.createdAt);
          return noteDate.isAfter(sevenDaysAgo);
        }).toList();
      } else if (_dateFilter == DateFilter.last30Days) {
        final thirtyDaysAgo = now.subtract(const Duration(days: 30));
        notes = notes.where((note) {
          final noteDate = DateTime.parse(note.createdAt);
          return noteDate.isAfter(thirtyDaysAgo);
        }).toList();
      } else if (_dateFilter == DateFilter.custom && _customStartDate != null && _customEndDate != null) {
        notes = notes.where((note) {
          final noteDate = DateTime.parse(note.createdAt);
          return noteDate.isAfter(_customStartDate!.subtract(const Duration(days: 1))) &&
              noteDate.isBefore(_customEndDate!.add(const Duration(days: 1)));
        }).toList();
      }
    }

    switch (_sortOrder) {
      case SortOrder.recent:
        notes.sort((a, b) => DateTime.parse(b.createdAt).compareTo(DateTime.parse(a.createdAt)));
        break;
      case SortOrder.oldest:
        notes.sort((a, b) => DateTime.parse(a.createdAt).compareTo(DateTime.parse(b.createdAt)));
        break;
      case SortOrder.alphabetical:
        notes.sort((a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()));
        break;
      case SortOrder.favoritesFirst:
        notes.sort((a, b) {
          final aIsFav = _favoriteNoteIds.contains(a.id);
          final bIsFav = _favoriteNoteIds.contains(b.id);
          if (aIsFav && !bIsFav) return -1;
          if (!aIsFav && bIsFav) return 1;
          return DateTime.parse(b.createdAt).compareTo(DateTime.parse(a.createdAt));
        });
        break;
    }

    setState(() => _filteredMyNotes = notes);
  }

  void _removeDateFilter() {
    setState(() {
      _dateFilter = DateFilter.all;
      _customStartDate = null;
      _customEndDate = null;
      _applyFiltersAndSort();
    });
  }

  void _toggleFavorite(int noteId) {
    setState(() {
      if (_favoriteNoteIds.contains(noteId)) {
        _favoriteNoteIds.remove(noteId);
      } else {
        _favoriteNoteIds.add(noteId);
      }
      _applyFiltersAndSort();
    });
  }

  Future<void> _deleteNote(NoteModel note) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Theme.of(context).colorScheme.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text('Delete Note', style: GoogleFonts.poppins(fontWeight: FontWeight.bold)),
        content: Text('Delete "${note.title}"?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text('Cancel', style: GoogleFonts.poppins()),
          ),
          GradientButton(
            text: 'Delete',
            isDanger: true,
            onPressed: () => Navigator.pop(ctx, true),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      final result = await ApiService.deleteNote(note.id);
      if (!mounted) return;
      if (result.ok) {
        await _fetchMyNotes();
      } else {
        _showError(result.error ?? 'Failed to delete note');
      }
    }
  }

  Future<void> _logout() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Theme.of(context).colorScheme.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text('Logout', style: GoogleFonts.poppins(fontWeight: FontWeight.bold)),
        content: const Text('Are you sure you want to log out?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text('Cancel', style: GoogleFonts.poppins()),
          ),
          GradientButton(
            text: 'Logout',
            isDanger: true,
            onPressed: () => Navigator.pop(ctx, true),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await ApiService.clearSession();
      if (!mounted) return;
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const LoginScreen()),
        (_) => false,
      );
    }
  }

  void _showError(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg, style: GoogleFonts.poppins()),
        backgroundColor: const Color(0xFFEF4444),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }

  String _formatDate(String dateStr) {
    try {
      final date = DateTime.parse(dateStr);
      return '${date.day}/${date.month}/${date.year}';
    } catch (e) {
      return '';
    }
  }

  String _formatDateRange(DateTime start, DateTime end) {
    return '${start.day}/${start.month}/${start.year} - ${end.day}/${end.month}/${end.year}';
  }

  Future<void> _selectDateRange() async {
    final initialDateRange = DateTimeRange(
      start: DateTime.now().subtract(const Duration(days: 7)),
      end: DateTime.now(),
    );
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime.now(),
      initialDateRange: initialDateRange,
    );
    if (picked != null) {
      setState(() {
        _dateFilter = DateFilter.custom;
        _customStartDate = picked.start;
        _customEndDate = picked.end;
        _applyFiltersAndSort();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(
        title: Text('Study Notes', style: GoogleFonts.poppins(fontWeight: FontWeight.bold)),
        actions: [
          IconButton(
            icon: const Icon(Icons.settings_outlined, size: 28),
            onPressed: () async {
              await Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (context) => const SettingsScreen(),
                ),
              );
            },
            tooltip: 'Settings',
          ),
          IconButton(
            icon: const Icon(Icons.logout_outlined, size: 28),
            onPressed: _logout,
            tooltip: 'Logout',
          ),
        ],
      ),
      body: IndexedStack(
        index: _currentTabIndex,
        children: [
          _buildMyNotesTab(cs, textTheme),
          _buildSharedNotesTab(cs, textTheme),
        ],
      ),
      bottomNavigationBar: GlassmorphicCard(
        borderRadius: 0,
        padding: EdgeInsets.zero,
        child: BottomNavigationBar(
          currentIndex: _currentTabIndex,
          onTap: (index) {
            setState(() => _currentTabIndex = index);
          },
          items: const [
            BottomNavigationBarItem(
              icon: Icon(Icons.notes_outlined),
              activeIcon: Icon(Icons.notes),
              label: 'My Notes',
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.people_outlined),
              activeIcon: Icon(Icons.people),
              label: 'Shared',
            ),
          ],
        ),
      ),
      floatingActionButton: _currentTabIndex == 0
          ? ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 200),
              child: GradientButton(
                text: 'Add Note',
                icon: Icons.add,
                onPressed: () async {
                  await Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const AddNoteScreen()),
                  );
                  _fetchMyNotes();
                },
              ),
            )
          : null,
    );
  }

  Widget _buildMyNotesTab(ColorScheme cs, TextTheme textTheme) {
    return RefreshIndicator(
      onRefresh: _fetchMyNotes,
      child: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(24, 24, 24, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  GlassmorphicCard(
                    borderRadius: 16,
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                    showBorder: false,
                    child: TextField(
                      controller: _searchCtrl,
                      decoration: InputDecoration(
                        hintText: 'Search notes...',
                        prefixIcon: Icon(Icons.search_outlined, color: cs.onSurfaceVariant),
                        suffixIcon: _search.isNotEmpty
                            ? IconButton(
                                icon: Icon(Icons.close, color: cs.onSurfaceVariant),
                                onPressed: () {
                                  _searchCtrl.clear();
                                  setState(() => _search = '');
                                  _fetchMyNotes();
                                },
                              )
                            : null,
                        border: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        focusedBorder: InputBorder.none,
                        errorBorder: InputBorder.none,
                        focusedErrorBorder: InputBorder.none,
                        filled: false,
                      ),
                      onChanged: (v) {
                        setState(() => _search = v.trim());
                        _fetchMyNotes();
                      },
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: GlassmorphicCard(
                          borderRadius: 16,
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                          showBorder: false,
                          child: DropdownButtonFormField<DateFilter>(
                            decoration: const InputDecoration(
                              border: InputBorder.none,
                              enabledBorder: InputBorder.none,
                              focusedBorder: InputBorder.none,
                              errorBorder: InputBorder.none,
                              focusedErrorBorder: InputBorder.none,
                              contentPadding: EdgeInsets.zero,
                              filled: false,
                            ),
                            value: _dateFilter,
                            items: const [
                              DropdownMenuItem(value: DateFilter.all, child: Text('All Notes')),
                              DropdownMenuItem(value: DateFilter.last7Days, child: Text('Last 7 Days')),
                              DropdownMenuItem(value: DateFilter.last30Days, child: Text('Last 30 Days')),
                              DropdownMenuItem(value: DateFilter.custom, child: Text('Custom Range')),
                            ],
                            onChanged: (value) {
                              if (value != null) {
                                if (value == DateFilter.custom) {
                                  _selectDateRange();
                                } else {
                                  setState(() {
                                    _dateFilter = value;
                                    _customStartDate = null;
                                    _customEndDate = null;
                                    _applyFiltersAndSort();
                                  });
                                }
                              }
                            },
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: GlassmorphicCard(
                          borderRadius: 16,
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                          showBorder: false,
                          child: DropdownButtonFormField<SortOrder>(
                            decoration: const InputDecoration(
                              border: InputBorder.none,
                              enabledBorder: InputBorder.none,
                              focusedBorder: InputBorder.none,
                              errorBorder: InputBorder.none,
                              focusedErrorBorder: InputBorder.none,
                              contentPadding: EdgeInsets.zero,
                              filled: false,
                            ),
                            initialValue: _sortOrder,
                            items: const [
                              DropdownMenuItem(value: SortOrder.recent, child: Text('Recent')),
                              DropdownMenuItem(value: SortOrder.oldest, child: Text('Oldest')),
                              DropdownMenuItem(value: SortOrder.alphabetical, child: Text('A-Z')),
                              DropdownMenuItem(value: SortOrder.favoritesFirst, child: Text('Favorites')),
                            ],
                            onChanged: (value) {
                              if (value != null) {
                                setState(() {
                                  _sortOrder = value;
                                  _applyFiltersAndSort();
                                });
                              }
                            },
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  if (_dateFilter != DateFilter.all)
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Chip(
                        label: Text(
                          _dateFilter == DateFilter.custom
                              ? _formatDateRange(_customStartDate!, _customEndDate!)
                              : _dateFilter == DateFilter.last7Days
                                  ? 'Last 7 Days'
                                  : 'Last 30 Days',
                        ),
                        deleteIcon: const Icon(Icons.close),
                        onDeleted: _removeDateFilter,
                      ),
                    ),
                ],
              ),
            ),
          ),
          if (_loadingMyNotes)
            const SliverFillRemaining(
              child: Center(child: CircularProgressIndicator()),
            )
          else if (_filteredMyNotes.isEmpty)
            SliverFillRemaining(
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.note_alt_outlined,
                        size: 80,
                        color: cs.onSurfaceVariant.withOpacity(0.6),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        _search.isNotEmpty || _dateFilter != DateFilter.all
                            ? 'No notes match your filters'
                            : 'No notes yet. Tap + to add one',
                        style: textTheme.bodyLarge?.copyWith(color: cs.onSurfaceVariant),
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                ),
              ),
            )
          else
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(24, 16, 24, 100),
              sliver: SliverList.separated(
                itemCount: _filteredMyNotes.length,
                separatorBuilder: (_, __) => const SizedBox(height: 12),
                itemBuilder: (_, i) {
                  final note = _filteredMyNotes[i];
                  final isFavorite = _favoriteNoteIds.contains(note.id);
                  return Dismissible(
                    key: Key(note.id.toString()),
                    direction: DismissDirection.endToStart,
                    confirmDismiss: (direction) async {
                      final confirmed = await showDialog<bool>(
                        context: context,
                        builder: (ctx) => AlertDialog(
                          backgroundColor: cs.surface,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                          title: Text('Delete Note', style: GoogleFonts.poppins(fontWeight: FontWeight.bold)),
                          content: Text('Delete "${note.title}"?'),
                          actions: [
                            TextButton(
                              onPressed: () => Navigator.pop(ctx, false),
                              child: Text('Cancel', style: GoogleFonts.poppins()),
                            ),
                            GradientButton(
                              text: 'Delete',
                              isDanger: true,
                              onPressed: () => Navigator.pop(ctx, true),
                            ),
                          ],
                        ),
                      );
                      if (confirmed == true) {
                        await _deleteNote(note);
                        return true;
                      }
                      return false;
                    },
                    background: Container(
                      decoration: const BoxDecoration(
                        color: Color(0xFFEF4444),
                        borderRadius: BorderRadius.all(Radius.circular(16)),
                      ),
                      alignment: Alignment.centerRight,
                      padding: const EdgeInsets.symmetric(horizontal: 24),
                      child: const Icon(Icons.delete_outlined, color: Colors.white, size: 32),
                    ),
                    child: _buildNoteCard(note, isFavorite, cs, textTheme),
                  );
                },
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildNoteCard(NoteModel note, bool isFavorite, ColorScheme cs, TextTheme textTheme) {
    return GestureDetector(
      onTap: () async {
        final updated = await Navigator.of(context).push(
          PageRouteBuilder(
            pageBuilder: (_, __, ___) => NoteDetailScreen(note: note),
            transitionsBuilder: (context, animation, secondaryAnimation, child) {
              const begin = Offset(1.0, 0.0);
              const end = Offset.zero;
              const curve = Curves.easeOutCubic;
              final tween = Tween(begin: begin, end: end).chain(CurveTween(curve: curve));
              return SlideTransition(
                position: animation.drive(tween),
                child: child,
              );
            },
          ),
        );
        if (updated == true) {
          _fetchMyNotes();
        }
      },
      child: GlassmorphicCard(
        borderRadius: 16,
        gradientColors: [
          cs.primary.withOpacity(0.1),
          cs.secondary.withOpacity(0.08),
        ],
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    note.title,
                    style: textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  if (note.content.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text(
                      note.content,
                      style: textTheme.bodyMedium?.copyWith(color: cs.onSurfaceVariant),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Icon(Icons.calendar_today_outlined, size: 14, color: cs.outline),
                      const SizedBox(width: 4),
                      Text(
                        _formatDate(note.createdAt),
                        style: textTheme.bodySmall?.copyWith(color: cs.outline),
                      ),
                      if (note.files.isNotEmpty) ...[
                        const SizedBox(width: 12),
                        Icon(Icons.attach_file_outlined, size: 14, color: cs.primary),
                        const SizedBox(width: 4),
                        Text(
                          '${note.files.length} file(s)',
                          style: textTheme.bodySmall?.copyWith(color: cs.primary),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  icon: Icon(
                    isFavorite ? Icons.star : Icons.star_border_outlined,
                    color: isFavorite ? Colors.amber : cs.outline,
                  ),
                  onPressed: () => _toggleFavorite(note.id),
                  tooltip: isFavorite ? 'Remove from Favorites' : 'Add to Favorites',
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSharedNotesTab(ColorScheme cs, TextTheme textTheme) {
    return RefreshIndicator(
      onRefresh: _fetchSharedNotes,
      child: CustomScrollView(
        slivers: [
          const SliverPadding(padding: EdgeInsets.only(top: 24)),
          if (_loadingSharedNotes)
            const SliverFillRemaining(
              child: Center(child: CircularProgressIndicator()),
            )
          else if (_sharedNotes.isEmpty)
            SliverFillRemaining(
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.people_outlined,
                        size: 80,
                        color: cs.onSurfaceVariant.withOpacity(0.6),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'No notes shared with you yet',
                        style: textTheme.bodyLarge?.copyWith(color: cs.onSurfaceVariant),
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                ),
              ),
            )
          else
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(24, 16, 24, 100),
              sliver: SliverList.separated(
                itemCount: _sharedNotes.length,
                separatorBuilder: (_, __) => const SizedBox(height: 12),
                itemBuilder: (_, i) {
                  final note = _sharedNotes[i];
                  return _buildSharedNoteCard(note, cs, textTheme);
                },
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildSharedNoteCard(Map<String, dynamic> note, ColorScheme cs, TextTheme textTheme) {
    return GestureDetector(
      onTap: () {
        Navigator.of(context).push(
          PageRouteBuilder(
            pageBuilder: (_, __, ___) => SharedNoteDetailScreen(
              id: note['id'],
              title: note['title'],
              content: note['content'],
              sharedByEmail: note['shared_by_email'],
              sharedAt: note['shared_at'],
              files: note['files'] ?? [],
            ),
            transitionsBuilder: (context, animation, secondaryAnimation, child) {
              const begin = Offset(1.0, 0.0);
              const end = Offset.zero;
              const curve = Curves.easeOutCubic;
              final tween = Tween(begin: begin, end: end).chain(CurveTween(curve: curve));
              return SlideTransition(
                position: animation.drive(tween),
                child: child,
              );
            },
          ),
        );
      },
      child: GlassmorphicCard(
        borderRadius: 16,
        gradientColors: [
          cs.secondary.withOpacity(0.12),
          cs.tertiary.withOpacity(0.08),
        ],
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [cs.secondary, cs.tertiary],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(16),
                  topRight: Radius.circular(16),
                ),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Row(
                children: [
                  Icon(Icons.people_outlined, color: Colors.white.withOpacity(0.9)),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Shared by ${note['shared_by_email']}',
                      style: GoogleFonts.poppins(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    note['title'],
                    style: textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  if (note['content'] != null && note['content'].isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text(
                      note['content'],
                      style: textTheme.bodyMedium?.copyWith(color: cs.onSurfaceVariant),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

