import 'package:flutter_test/flutter_test.dart';
import 'package:study_notes_app/models/models.dart';

void main() {
  group('parseDelta', () {
    test('accepts a list of ops, an {ops: [...]} map or a JSON string', () {
      final ops = [
        {'insert': 'Hello\n'},
      ];
      expect(parseDelta(ops), ops);
      expect(parseDelta({'ops': ops}), ops);
      expect(parseDelta('[{"insert":"Hello\\n"}]'), ops);
    });

    test('returns null for empty or malformed input', () {
      expect(parseDelta(null), isNull);
      expect(parseDelta(''), isNull);
      expect(parseDelta('not json'), isNull);
      expect(parseDelta(<dynamic>[]), isNull);
      expect(parseDelta({'foo': 1}), isNull);
    });
  });

  group('initialsOf', () {
    test('uses first and last name, skipping titles', () {
      expect(initialsOf('Ayesha Khan'), 'AK');
      expect(initialsOf('Dr. Sara Malik'), 'SM');
      expect(initialsOf('prof ali raza khan'), 'AK');
      expect(initialsOf('ayesha'), 'A');
      expect(initialsOf('john.doe'), 'JD');
      expect(initialsOf('   '), '?');
    });
  });

  group('Note', () {
    final note = Note.fromJson({
      'id': 1,
      'title': 'T',
      'content': 'one two  three\nfour',
      'content_delta': null,
      'subject_id': 3,
      'is_favorite': true,
      'created_at': '2026-12-01T10:00:00Z',
      'updated_at': '2026-12-02T10:00:00Z',
      'files': [
        {'id': 9, 'name': 'a.png', 'mime_type': 'image/png', 'file_type': 'image', 'size': 10, 'url': '/api/files/9'},
      ],
    });

    test('parses JSON and counts words', () {
      expect(note.wordCount, 4);
      expect(note.readingMinutes, 1);
      expect(note.files.single.id, 9);
      expect(note.subjectId, 3);
    });

    test('copyWith can clear the subject', () {
      expect(note.copyWith(clearSubject: true).subjectId, isNull);
      expect(note.copyWith(isFavorite: false).isFavorite, isFalse);
    });
  });
}
