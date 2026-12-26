import 'dart:convert';

DateTime _date(Object? value) =>
    value is String ? (DateTime.tryParse(value)?.toLocal() ?? DateTime.now()) : DateTime.now();

class AppUser {
  const AppUser({required this.id, required this.email, required this.displayName});

  final int id;
  final String email;
  final String displayName;

  factory AppUser.fromJson(Map<String, dynamic> json) => AppUser(
        id: json['id'] as int,
        email: json['email'] as String,
        displayName: (json['display_name'] as String?) ?? (json['email'] as String).split('@').first,
      );

  Map<String, dynamic> toJson() => {'id': id, 'email': email, 'display_name': displayName};

  String get initials => initialsOf(displayName);
}

const _honorifics = {'dr', 'mr', 'mrs', 'ms', 'miss', 'prof', 'sir', 'engr'};

/// Two-letter initials for an avatar: "Dr. Sara Malik" -> "SM", "ayesha" -> "A".
String initialsOf(String name) {
  var parts = name.trim().split(RegExp(r'[\s._-]+')).where((p) => p.isNotEmpty).toList();
  final named = parts.where((p) => !_honorifics.contains(p.toLowerCase())).toList();
  if (named.isNotEmpty) parts = named;
  if (parts.isEmpty) return '?';
  if (parts.length == 1) return parts.first.substring(0, 1).toUpperCase();
  return (parts.first[0] + parts.last[0]).toUpperCase();
}

class Attachment {
  const Attachment({
    required this.id,
    required this.name,
    required this.mimeType,
    required this.fileType,
    required this.size,
    required this.url,
  });

  final int id;
  final String name;
  final String mimeType;
  final String fileType; // 'image' | 'pdf'
  final int size;
  final String url;

  bool get isImage => fileType == 'image';

  factory Attachment.fromJson(Map<String, dynamic> json) => Attachment(
        id: json['id'] as int,
        name: json['name'] as String,
        mimeType: json['mime_type'] as String,
        fileType: json['file_type'] as String,
        size: json['size'] as int,
        url: json['url'] as String,
      );
}

class Subject {
  const Subject({
    required this.id,
    required this.name,
    required this.color,
    required this.icon,
    required this.noteCount,
  });

  final int id;
  final String name;
  final String color; // '#RRGGBB'
  final String icon;
  final int noteCount;

  factory Subject.fromJson(Map<String, dynamic> json) => Subject(
        id: json['id'] as int,
        name: json['name'] as String,
        color: json['color'] as String,
        icon: json['icon'] as String,
        noteCount: (json['note_count'] as int?) ?? 0,
      );

  Subject copyWith({int? noteCount}) =>
      Subject(id: id, name: name, color: color, icon: icon, noteCount: noteCount ?? this.noteCount);
}

class Note {
  const Note({
    required this.id,
    required this.title,
    required this.content,
    required this.contentDelta,
    required this.subjectId,
    required this.isFavorite,
    required this.shareCount,
    required this.createdAt,
    required this.updatedAt,
    required this.files,
  });

  final int id;
  final String title;

  /// Plain-text version (search, previews, word count).
  final String content;

  /// Quill Delta ops, or null for legacy plain-text notes.
  final List<dynamic>? contentDelta;
  final int? subjectId;
  final bool isFavorite;
  final int shareCount;
  final DateTime createdAt;
  final DateTime updatedAt;
  final List<Attachment> files;

  factory Note.fromJson(Map<String, dynamic> json) => Note(
        id: json['id'] as int,
        title: json['title'] as String,
        content: (json['content'] as String?) ?? '',
        contentDelta: parseDelta(json['content_delta']),
        subjectId: json['subject_id'] as int?,
        isFavorite: (json['is_favorite'] as bool?) ?? false,
        shareCount: (json['share_count'] as int?) ?? 0,
        createdAt: _date(json['created_at']),
        updatedAt: _date(json['updated_at']),
        files: ((json['files'] as List?) ?? const [])
            .map((f) => Attachment.fromJson(f as Map<String, dynamic>))
            .toList(),
      );

  Note copyWith({bool? isFavorite, int? subjectId, bool clearSubject = false, List<Attachment>? files}) => Note(
        id: id,
        title: title,
        content: content,
        contentDelta: contentDelta,
        subjectId: clearSubject ? null : (subjectId ?? this.subjectId),
        isFavorite: isFavorite ?? this.isFavorite,
        shareCount: shareCount,
        createdAt: createdAt,
        updatedAt: updatedAt,
        files: files ?? this.files,
      );

  int get wordCount => content.trim().isEmpty ? 0 : content.trim().split(RegExp(r'\s+')).length;

  /// Rough reading time at ~200 words per minute.
  int get readingMinutes => (wordCount / 200).ceil().clamp(1, 999);
}

class SharedNote {
  const SharedNote({
    required this.id,
    required this.title,
    required this.content,
    required this.contentDelta,
    required this.sharedByName,
    required this.sharedByEmail,
    required this.sharedAt,
    required this.updatedAt,
    required this.files,
  });

  final int id; // the note id
  final String title;
  final String content;
  final List<dynamic>? contentDelta;
  final String sharedByName;
  final String sharedByEmail;
  final DateTime sharedAt;
  final DateTime updatedAt;
  final List<Attachment> files;

  factory SharedNote.fromJson(Map<String, dynamic> json) {
    final by = (json['shared_by'] as Map?)?.cast<String, dynamic>() ?? const {};
    return SharedNote(
      id: json['id'] as int,
      title: json['title'] as String,
      content: (json['content'] as String?) ?? '',
      contentDelta: parseDelta(json['content_delta']),
      sharedByName: (by['display_name'] as String?) ?? 'Someone',
      sharedByEmail: (by['email'] as String?) ?? '',
      sharedAt: _date(json['shared_at']),
      updatedAt: _date(json['updated_at']),
      files: ((json['files'] as List?) ?? const [])
          .map((f) => Attachment.fromJson(f as Map<String, dynamic>))
          .toList(),
    );
  }
}

class ShareRecipient {
  const ShareRecipient({required this.userId, required this.email, required this.displayName});

  final int userId;
  final String email;
  final String displayName;

  factory ShareRecipient.fromJson(Map<String, dynamic> json) => ShareRecipient(
        userId: json['user_id'] as int,
        email: json['email'] as String,
        displayName: (json['display_name'] as String?) ?? json['email'] as String,
      );
}

/// Accepts a Delta as a JSON string, a list of ops or `{"ops": [...]}`.
List<dynamic>? parseDelta(Object? raw) {
  if (raw == null) return null;
  Object? value = raw;
  if (value is String) {
    if (value.isEmpty) return null;
    try {
      value = jsonDecode(value);
    } on FormatException {
      return null;
    }
  }
  if (value is Map && value['ops'] is List) return value['ops'] as List;
  if (value is List && value.isNotEmpty) return value;
  return null;
}
