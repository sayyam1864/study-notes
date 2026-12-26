class FileModel {
  final int id;
  final int noteId;
  final String filePath;
  final String fileType; // 'image' | 'pdf'
  final String uploadedAt;

  const FileModel({
    required this.id,
    required this.noteId,
    required this.filePath,
    required this.fileType,
    required this.uploadedAt,
  });

  factory FileModel.fromJson(Map<String, dynamic> json) {
    return FileModel(
      id: json['id'] as int,
      noteId: json['note_id'] as int,
      filePath: json['file_path'] as String,
      fileType: json['file_type'] as String,
      uploadedAt: json['uploaded_at'] as String,
    );
  }
}

class NoteModel {
  final int id;
  final int userId;
  final String title;
  final String content;
  final String createdAt;
  final String updatedAt;
  final List<FileModel> files;

  const NoteModel({
    required this.id,
    required this.userId,
    required this.title,
    required this.content,
    required this.createdAt,
    required this.updatedAt,
    required this.files,
  });

  factory NoteModel.fromJson(Map<String, dynamic> json) {
    final rawFiles = json['files'] as List<dynamic>? ?? [];
    return NoteModel(
      id: json['id'] as int,
      userId: json['user_id'] as int,
      title: json['title'] as String,
      content: json['content'] as String? ?? '',
      createdAt: json['created_at'] as String,
      updatedAt: json['updated_at'] as String,
      files: rawFiles.map((f) => FileModel.fromJson(f as Map<String, dynamic>)).toList(),
    );
  }
}
