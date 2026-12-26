import 'package:flutter_test/flutter_test.dart';
import 'package:study_notes_app/models/models.dart';
import 'package:study_notes_app/state/note_filters.dart';
import 'package:study_notes_app/state/settings_provider.dart';

final _now = DateTime(2026, 12, 26, 12);

Note _note(
  int id,
  String title, {
  String content = '',
  int? subjectId,
  bool favorite = false,
  int editedDaysAgo = 0,
  int createdDaysAgo = 0,
}) =>
    Note(
      id: id,
      title: title,
      content: content,
      contentDelta: null,
      subjectId: subjectId,
      isFavorite: favorite,
      shareCount: 0,
      createdAt: _now.subtract(Duration(days: createdDaysAgo)),
      updatedAt: _now.subtract(Duration(days: editedDaysAgo)),
      files: const [],
    );

void main() {
  final notes = [
    _note(1, 'Fitts law', content: 'Movement time and target width', subjectId: 10, editedDaysAgo: 1, createdDaysAgo: 20),
    _note(2, 'Deadlocks', content: 'Coffman conditions', subjectId: 20, favorite: true, editedDaysAgo: 10, createdDaysAgo: 12),
    _note(3, 'arrays recap', editedDaysAgo: 40, createdDaysAgo: 40),
    _note(4, 'Heuristics', content: 'Nielsen', subjectId: 10, favorite: true, editedDaysAgo: 3, createdDaysAgo: 5),
  ];

  List<int> ids(List<Note> list) => [for (final n in list) n.id];

  group('filterNotes', () {
    test('sorts by most recently edited by default', () {
      expect(ids(filterNotes(notes, now: _now)), [1, 4, 2, 3]);
    });

    test('searches title and content, case-insensitively', () {
      expect(ids(filterNotes(notes, query: 'fitts', now: _now)), [1]);
      expect(ids(filterNotes(notes, query: 'COFFMAN', now: _now)), [2]);
      expect(filterNotes(notes, query: 'nothing matches', now: _now), isEmpty);
    });

    test('filters by subject, unfiled and favourites', () {
      expect(ids(filterNotes(notes, subject: const OneSubject(10), now: _now)), [1, 4]);
      expect(ids(filterNotes(notes, subject: const Unfiled(), now: _now)), [3]);
      expect(ids(filterNotes(notes, favoritesOnly: true, now: _now)), [4, 2]);
    });

    test('filters by date window', () {
      expect(ids(filterNotes(notes, date: DateFilter.week, now: _now)), [1, 4]);
      expect(ids(filterNotes(notes, date: DateFilter.month, now: _now)), [1, 4, 2]);
      expect(
        ids(filterNotes(
          notes,
          date: DateFilter.custom,
          rangeStart: _now.subtract(const Duration(days: 10)),
          rangeEnd: _now.subtract(const Duration(days: 3)),
          now: _now,
        )),
        [4, 2],
      );
    });

    test('supports every sort order', () {
      expect(ids(filterNotes(notes, sort: NoteSort.newest, now: _now)), [4, 2, 1, 3]);
      expect(ids(filterNotes(notes, sort: NoteSort.oldest, now: _now)), [3, 1, 2, 4]);
      expect(ids(filterNotes(notes, sort: NoteSort.alphabetical, now: _now)), [3, 2, 1, 4]);
    });
  });

  group('SubjectSelection.parse', () {
    test('maps URL values to selections and back', () {
      expect(SubjectSelection.parse(null), isA<AllSubjects>());
      expect(SubjectSelection.parse('none'), isA<Unfiled>());
      expect((SubjectSelection.parse('7') as OneSubject).id, 7);
      expect(SubjectSelection.parse('abc'), isA<AllSubjects>());
      expect(const OneSubject(7).query, '7');
      expect(const Unfiled().query, 'none');
    });
  });
}
