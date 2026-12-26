import '../models/models.dart';
import 'settings_provider.dart';

enum DateFilter { any, week, month, custom }

/// Which subject to show: everything, unfiled notes only, or one subject.
sealed class SubjectSelection {
  const SubjectSelection();

  static SubjectSelection parse(String? raw) {
    if (raw == null || raw.isEmpty) return const AllSubjects();
    if (raw == 'none') return const Unfiled();
    final id = int.tryParse(raw);
    return id == null ? const AllSubjects() : OneSubject(id);
  }

  String? get query;
}

class AllSubjects extends SubjectSelection {
  const AllSubjects();
  @override
  String? get query => null;
}

class Unfiled extends SubjectSelection {
  const Unfiled();
  @override
  String? get query => 'none';
}

class OneSubject extends SubjectSelection {
  const OneSubject(this.id);
  final int id;
  @override
  String? get query => '$id';
}

/// Pure filtering + sorting used by the notes screens (and unit-tested).
List<Note> filterNotes(
  List<Note> notes, {
  String query = '',
  SubjectSelection subject = const AllSubjects(),
  bool favoritesOnly = false,
  DateFilter date = DateFilter.any,
  DateTime? rangeStart,
  DateTime? rangeEnd,
  NoteSort sort = NoteSort.recentlyEdited,
  DateTime? now,
}) {
  final q = query.trim().toLowerCase();
  final today = now ?? DateTime.now();

  bool inDate(Note n) {
    switch (date) {
      case DateFilter.any:
        return true;
      case DateFilter.week:
        return n.updatedAt.isAfter(today.subtract(const Duration(days: 7)));
      case DateFilter.month:
        return n.updatedAt.isAfter(today.subtract(const Duration(days: 30)));
      case DateFilter.custom:
        if (rangeStart == null || rangeEnd == null) return true;
        final start = DateTime(rangeStart.year, rangeStart.month, rangeStart.day);
        final end = DateTime(rangeEnd.year, rangeEnd.month, rangeEnd.day).add(const Duration(days: 1));
        return !n.updatedAt.isBefore(start) && n.updatedAt.isBefore(end);
    }
  }

  final result = notes.where((n) {
    if (favoritesOnly && !n.isFavorite) return false;
    switch (subject) {
      case AllSubjects():
        break;
      case Unfiled():
        if (n.subjectId != null) return false;
      case OneSubject(:final id):
        if (n.subjectId != id) return false;
    }
    if (!inDate(n)) return false;
    if (q.isNotEmpty && !n.title.toLowerCase().contains(q) && !n.content.toLowerCase().contains(q)) return false;
    return true;
  }).toList();

  int byTitle(Note a, Note b) => a.title.toLowerCase().compareTo(b.title.toLowerCase());
  result.sort(switch (sort) {
    NoteSort.recentlyEdited => (a, b) => b.updatedAt.compareTo(a.updatedAt),
    NoteSort.newest => (a, b) => b.createdAt.compareTo(a.createdAt),
    NoteSort.oldest => (a, b) => a.createdAt.compareTo(b.createdAt),
    NoteSort.alphabetical => byTitle,
  });
  return result;
}
