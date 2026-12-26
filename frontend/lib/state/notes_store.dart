import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../core/api_client.dart';
import '../models/models.dart';

/// A file chosen in the editor that hasn't been uploaded yet.
class PendingFile {
  const PendingFile({required this.name, required this.bytes});

  final String name;
  final Uint8List bytes;

  bool get isPdf => name.toLowerCase().endsWith('.pdf');
  int get size => bytes.length;
}

/// The signed-in user's notes, subjects and shared notes.
///
/// Lists are loaded once and filtered/sorted on the client, so search is
/// instant and doesn't hit the server on every keystroke.
class NotesStore extends ChangeNotifier {
  NotesStore(this.api);

  final ApiClient api;

  List<Note> _notes = [];
  List<Subject> _subjects = [];
  List<SharedNote> _shared = [];
  final Map<String, Uint8List> _bytesCache = {};

  bool _loaded = false;
  bool _loading = false;
  bool _loadingShared = false;
  String? _error;

  List<Note> get notes => List.unmodifiable(_notes);
  List<Subject> get subjects => List.unmodifiable(_subjects);
  List<SharedNote> get shared => List.unmodifiable(_shared);
  bool get loaded => _loaded;
  bool get loading => _loading;
  bool get loadingShared => _loadingShared;
  String? get error => _error;

  int get favoriteCount => _notes.where((n) => n.isFavorite).length;

  Note? noteById(int id) {
    for (final n in _notes) {
      if (n.id == id) return n;
    }
    return null;
  }

  Subject? subjectById(int? id) {
    if (id == null) return null;
    for (final s in _subjects) {
      if (s.id == id) return s;
    }
    return null;
  }

  SharedNote? sharedById(int id) {
    for (final n in _shared) {
      if (n.id == id) return n;
    }
    return null;
  }

  void clear() {
    _notes = [];
    _subjects = [];
    _shared = [];
    _bytesCache.clear();
    _loaded = false;
    _error = null;
    notifyListeners();
  }

  // ── Loading ────────────────────────────────────────────────────────────

  Future<void> loadAll() async {
    if (_loading) return;
    _loading = true;
    _error = null;
    notifyListeners();
    try {
      final results = await Future.wait([api.get('/notes'), api.get('/subjects')]);
      _notes = _parseNotes(results[0]);
      _subjects = _parseSubjects(results[1]);
      _loaded = true;
    } on ApiException catch (e) {
      _error = e.message;
    } finally {
      _loading = false;
      notifyListeners();
    }
    loadShared();
  }

  Future<void> loadShared() async {
    _loadingShared = true;
    notifyListeners();
    try {
      final res = await api.get('/shared-notes');
      _shared = ((res['notes'] as List?) ?? const [])
          .map((n) => SharedNote.fromJson(n as Map<String, dynamic>))
          .toList();
    } on ApiException catch (e) {
      _error ??= e.message;
    } finally {
      _loadingShared = false;
      notifyListeners();
    }
  }

  /// Fetch one note (used when opening a deep link before the list has loaded).
  Future<Note> fetchNote(int id) async {
    final note = Note.fromJson(await api.get('/notes/$id'));
    _upsert(note);
    notifyListeners();
    return note;
  }

  Future<SharedNote> fetchShared(int id) async {
    final note = SharedNote.fromJson(await api.get('/shared-notes/$id'));
    final i = _shared.indexWhere((n) => n.id == id);
    if (i >= 0) {
      _shared[i] = note;
    } else {
      _shared.insert(0, note);
    }
    notifyListeners();
    return note;
  }

  // ── Notes ──────────────────────────────────────────────────────────────

  /// Create or update a note, then sync its attachments.
  ///
  /// Files are uploaded one request at a time so each stays under the host's
  /// request-size limit. Returns the saved note.
  Future<Note> saveNote({
    int? id,
    required String title,
    required List<dynamic> delta,
    required String plainText,
    required int? subjectId,
    List<PendingFile> newFiles = const [],
    List<int> removedFileIds = const [],
  }) async {
    final body = {
      'title': title,
      'content': plainText,
      'content_delta': jsonEncode(delta),
      'subject_id': subjectId,
    };
    var note = Note.fromJson(id == null ? await api.post('/notes', body) : await api.patch('/notes/$id', body));

    for (final fileId in removedFileIds) {
      await api.delete('/files/$fileId');
    }
    final failures = <String>[];
    for (final file in newFiles) {
      try {
        await api.upload('/notes/${note.id}/files', bytes: file.bytes, filename: file.name);
      } on ApiException catch (e) {
        failures.add('${file.name}: ${e.message}');
      }
    }
    if (newFiles.isNotEmpty || removedFileIds.isNotEmpty) {
      note = Note.fromJson(await api.get('/notes/${note.id}'));
    }

    _upsert(note);
    await _refreshSubjectCounts();
    notifyListeners();
    if (failures.isNotEmpty) {
      throw ApiException('Note saved, but some attachments failed:\n${failures.join('\n')}');
    }
    return note;
  }

  Future<void> toggleFavorite(Note note) async {
    final updated = note.copyWith(isFavorite: !note.isFavorite);
    _upsert(updated); // optimistic
    notifyListeners();
    try {
      await api.patch('/notes/${note.id}', {'is_favorite': updated.isFavorite});
    } on ApiException {
      _upsert(note);
      notifyListeners();
      rethrow;
    }
  }

  Future<void> moveToSubject(Note note, int? subjectId) async {
    final res = await api.patch('/notes/${note.id}', {'subject_id': subjectId});
    _upsert(Note.fromJson(res));
    await _refreshSubjectCounts();
    notifyListeners();
  }

  Future<void> deleteNote(Note note) async {
    await api.delete('/notes/${note.id}');
    _notes.removeWhere((n) => n.id == note.id);
    await _refreshSubjectCounts();
    notifyListeners();
  }

  Future<Note> duplicate(int noteId) async {
    final note = Note.fromJson(await api.post('/notes/$noteId/copy'));
    _upsert(note);
    await _refreshSubjectCounts();
    notifyListeners();
    return note;
  }

  // ── Sharing ────────────────────────────────────────────────────────────

  Future<String> share(Note note, List<String> emails) async {
    final res = await api.post('/notes/${note.id}/share', {'emails': emails});
    await fetchNote(note.id); // refresh share_count
    return res['message'] as String? ?? 'Note shared.';
  }

  Future<List<ShareRecipient>> recipients(int noteId) async {
    final res = await api.get('/notes/$noteId/shares');
    return ((res['recipients'] as List?) ?? const [])
        .map((r) => ShareRecipient.fromJson(r as Map<String, dynamic>))
        .toList();
  }

  Future<void> revokeShare(int noteId, int userId) async {
    await api.delete('/notes/$noteId/shares/$userId');
    await fetchNote(noteId);
  }

  Future<void> leaveShared(int noteId) async {
    await api.delete('/shared-notes/$noteId');
    _shared.removeWhere((n) => n.id == noteId);
    notifyListeners();
  }

  // ── Subjects ───────────────────────────────────────────────────────────

  Future<Subject> createSubject({required String name, required String color, required String icon}) async {
    final subject = Subject.fromJson(await api.post('/subjects', {'name': name, 'color': color, 'icon': icon}));
    _subjects = [..._subjects, subject]..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    notifyListeners();
    return subject;
  }

  Future<void> updateSubject(Subject s, {required String name, required String color, required String icon}) async {
    final updated = Subject.fromJson(await api.patch('/subjects/${s.id}', {'name': name, 'color': color, 'icon': icon}));
    _subjects = _subjects.map((x) => x.id == s.id ? updated : x).toList()
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    notifyListeners();
  }

  Future<void> deleteSubject(Subject s) async {
    await api.delete('/subjects/${s.id}');
    _subjects.removeWhere((x) => x.id == s.id);
    _notes = _notes.map((n) => n.subjectId == s.id ? n.copyWith(clearSubject: true) : n).toList();
    notifyListeners();
  }

  // ── Attachments ────────────────────────────────────────────────────────

  Future<Uint8List> attachmentBytes(Attachment file) async {
    final cached = _bytesCache[file.url];
    if (cached != null) return cached;
    final bytes = await api.getBytes(file.url);
    _bytesCache[file.url] = bytes;
    return bytes;
  }

  // ── Internals ──────────────────────────────────────────────────────────

  void _upsert(Note note) {
    final i = _notes.indexWhere((n) => n.id == note.id);
    if (i >= 0) {
      _notes[i] = note;
    } else {
      _notes.insert(0, note);
    }
  }

  Future<void> _refreshSubjectCounts() async {
    final counts = <int, int>{};
    for (final n in _notes) {
      if (n.subjectId != null) counts[n.subjectId!] = (counts[n.subjectId!] ?? 0) + 1;
    }
    _subjects = _subjects.map((s) => s.copyWith(noteCount: counts[s.id] ?? 0)).toList();
  }

  static List<Note> _parseNotes(Map<String, dynamic> res) =>
      ((res['notes'] as List?) ?? const []).map((n) => Note.fromJson(n as Map<String, dynamic>)).toList();

  static List<Subject> _parseSubjects(Map<String, dynamic> res) =>
      ((res['subjects'] as List?) ?? const []).map((s) => Subject.fromJson(s as Map<String, dynamic>)).toList();
}
