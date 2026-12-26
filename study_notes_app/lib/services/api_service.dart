import 'dart:convert';
import 'dart:developer' as dev;
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/note_model.dart';

// ─────────────────────────────────────────────────────────────
// ApiException  (used internally and by the screens)
// ─────────────────────────────────────────────────────────────

class ApiException implements Exception {
  final String message;
  final int statusCode;
  const ApiException(this.message, this.statusCode);

  @override
  String toString() => 'ApiException($statusCode): $message';
}

// ─────────────────────────────────────────────────────────────
// ApiResult — thin wrapper returned by every public method
//
//   • On success  → ApiResult.ok(data)
//   • On failure  → ApiResult.fail(message)  (data is null)
//
// Callers check `result.ok` before using `result.data`.
// ─────────────────────────────────────────────────────────────

class ApiResult<T> {
  final bool ok;
  final T? data;
  final String? error;

  const ApiResult._({required this.ok, this.data, this.error});

  factory ApiResult.success(T data) => ApiResult._(ok: true, data: data);
  factory ApiResult.failure(String message) =>
      ApiResult._(ok: false, error: message);
}

// ─────────────────────────────────────────────────────────────
// ApiService
// ─────────────────────────────────────────────────────────────

class ApiService {
  /// Base URL — uses 10.0.2.2 so Android emulator reaches host localhost.
  /// Change to your LAN IP for physical device testing.
  static const String _base = 'http://localhost:5000/api';
  static const String _tag = 'ApiService';

  // ── Token / session ────────────────────────────────────────

  static Future<String?> getToken() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString('jwt_token');
  }

  static Future<void> saveToken(String token) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('jwt_token', token);
  }

  static Future<void> saveUserId(int userId) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('user_id', userId);
  }

  static Future<int?> getUserId() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getInt('user_id');
  }

  static Future<void> clearSession() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('jwt_token');
    await prefs.remove('user_id');
    dev.log('Session cleared.', name: _tag);
  }

  // ── Private helpers ────────────────────────────────────────

  /// Returns headers with Content-Type + (if available) the stored JWT.
  static Future<Map<String, String>> _authHeaders() async {
    final token = await getToken();
    return {
      'Content-Type': 'application/json',
      if (token != null) 'Authorization': 'Bearer $token',
    };
  }

  /// Logs the request + response, then decodes the JSON body.
  /// Throws [ApiException] if status >= 400.
  static Map<String, dynamic> _decode(http.Response res, String label) {
    dev.log('[$label] ${res.request?.method} ${res.request?.url} → ${res.statusCode}',
        name: _tag);
    if (res.body.isNotEmpty) {
      dev.log('[$label] body: ${res.body}', name: _tag);
    }

    late final Map<String, dynamic> json;
    try {
      json = jsonDecode(res.body) as Map<String, dynamic>;
    } catch (e) {
      dev.log('[$label] JSON parse error: $e', name: _tag, level: 900);
      throw ApiException('Invalid server response.', res.statusCode);
    }

    if (res.statusCode >= 400) {
      final msg = json['error'] as String? ?? 'Request failed (${res.statusCode}).';
      dev.log('[$label] API error: $msg', name: _tag, level: 900);
      throw ApiException(msg, res.statusCode);
    }

    return json;
  }

  // ─────────────────────────────────────────────────────────────
  // Auth
  // ─────────────────────────────────────────────────────────────

  /// Authenticate with [email] and [password].
  ///
  /// Returns an [ApiResult] whose [data] is `{ 'token': String, 'user_id': int }`.
  /// Returns `null` data on any failure; the [error] field contains a message.
  static Future<ApiResult<Map<String, dynamic>>> login(
      String email, String password) async {
    dev.log('login() email=$email', name: _tag);
    try {
      final res = await http.post(
        Uri.parse('$_base/auth/login'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'email': email, 'password': password}),
      );
      final body = _decode(res, 'login');
      return ApiResult.success(body);
    } on ApiException catch (e) {
      return ApiResult.failure(e.message);
    } on SocketException {
      dev.log('login() network error', name: _tag, level: 900);
      return ApiResult.failure('Cannot connect to server. Is it running?');
    } catch (e) {
      dev.log('login() unexpected: $e', name: _tag, level: 900);
      return ApiResult.failure('An unexpected error occurred.');
    }
  }

  /// Register with [email] and [password].
  ///
  /// Returns an [ApiResult] whose [data] is `{ 'token': String, 'user_id': int }`.
  static Future<ApiResult<Map<String, dynamic>>> signup(
      String email, String password) async {
    dev.log('signup() email=$email', name: _tag);
    try {
      final res = await http.post(
        Uri.parse('$_base/auth/signup'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'email': email, 'password': password}),
      );
      final body = _decode(res, 'signup');
      return ApiResult.success(body);
    } on ApiException catch (e) {
      return ApiResult.failure(e.message);
    } on SocketException {
      dev.log('signup() network error', name: _tag, level: 900);
      return ApiResult.failure('Cannot connect to server. Is it running?');
    } catch (e) {
      dev.log('signup() unexpected: $e', name: _tag, level: 900);
      return ApiResult.failure('An unexpected error occurred.');
    }
  }

  // ─────────────────────────────────────────────────────────────
  // Notes
  // ─────────────────────────────────────────────────────────────

  /// Fetch all notes for the authenticated user.
  ///
  /// Pass [searchQuery] to filter by title/content (case-insensitive).
  /// Returns `null` data on failure.
  static Future<ApiResult<List<NoteModel>>> getNotes({String? searchQuery}) async {
    dev.log('getNotes() search=$searchQuery', name: _tag);
    try {
      final uri = Uri.parse('$_base/notes').replace(
        queryParameters:
            (searchQuery != null && searchQuery.isNotEmpty) ? {'search': searchQuery} : null,
      );
      final res = await http.get(uri, headers: await _authHeaders());
      final body = _decode(res, 'getNotes');
      final rawList = body['notes'] as List<dynamic>;
      final notes =
          rawList.map((e) => NoteModel.fromJson(e as Map<String, dynamic>)).toList();
      dev.log('getNotes() returned ${notes.length} note(s)', name: _tag);
      return ApiResult.success(notes);
    } on ApiException catch (e) {
      return ApiResult.failure(e.message);
    } on SocketException {
      dev.log('getNotes() network error', name: _tag, level: 900);
      return ApiResult.failure('Cannot connect to server.');
    } catch (e) {
      dev.log('getNotes() unexpected: $e', name: _tag, level: 900);
      return ApiResult.failure('Failed to load notes.');
    }
  }

  /// Create a note with optional [files] attachments (images or PDFs, max 3).
  ///
  /// Returns an [ApiResult] whose [data] is the created [NoteModel].
  static Future<ApiResult<NoteModel>> addNote({
    required String title,
    String content = '',
    List<XFile>? files,
  }) async {
    final effectiveFiles = files ?? [];
    dev.log('addNote() title="$title" hasFiles=${effectiveFiles.isNotEmpty}', name: _tag);
    try {
      http.Response res;
      final token = await getToken();
      final bearerHeader = <String, String>{
        if (token != null) 'Authorization': 'Bearer $token',
      };

      if (effectiveFiles.isNotEmpty) {
        // ── multipart/form-data ──
        final request = http.MultipartRequest('POST', Uri.parse('$_base/notes'))
          ..headers.addAll(bearerHeader)
          ..fields['title'] = title
          ..fields['content'] = content;
        for (int i = 0; i < effectiveFiles.length; i++) {
          final xfile = effectiveFiles[i];
          if (kIsWeb) {
            final bytes = await xfile.readAsBytes();
            request.files.add(http.MultipartFile.fromBytes(
              'files',
              bytes,
              filename: xfile.name,
            ));
          } else {
            request.files.add(
              await http.MultipartFile.fromPath(
                'files',
                xfile.path,
                filename: xfile.name,
              ),
            );
          }
        }
        final streamed = await request.send();
        res = await http.Response.fromStream(streamed);
      } else {
        // ── plain JSON ──
        res = await http.post(
          Uri.parse('$_base/notes'),
          headers: {...bearerHeader, 'Content-Type': 'application/json'},
          body: jsonEncode({'title': title, 'content': content}),
        );
      }

      final body = _decode(res, 'addNote');
      final note = NoteModel.fromJson(body['note'] as Map<String, dynamic>);
      dev.log('addNote() created note id=${note.id}', name: _tag);
      return ApiResult.success(note);
    } on ApiException catch (e) {
      return ApiResult.failure(e.message);
    } on SocketException {
      dev.log('addNote() network error', name: _tag, level: 900);
      return ApiResult.failure('Cannot connect to server.');
    } catch (e) {
      dev.log('addNote() unexpected: $e', name: _tag, level: 900);
      return ApiResult.failure('Failed to create note.');
    }
  }

  /// Update [title] and/or [content] of an existing note.
  ///
  /// Returns an [ApiResult] whose [data] is the updated [NoteModel].
  static Future<ApiResult<NoteModel>> updateNote(
    int id, {
    String? title,
    String? content,
  }) async {
    dev.log('updateNote() id=$id', name: _tag);
    try {
      final payload = <String, String>{
        if (title != null) 'title': title,
        if (content != null) 'content': content,
      };
      final res = await http.put(
        Uri.parse('$_base/notes/$id'),
        headers: await _authHeaders(),
        body: jsonEncode(payload),
      );
      final body = _decode(res, 'updateNote');
      final note = NoteModel.fromJson(body);
      dev.log('updateNote() success id=$id', name: _tag);
      return ApiResult.success(note);
    } on ApiException catch (e) {
      return ApiResult.failure(e.message);
    } on SocketException {
      dev.log('updateNote() network error', name: _tag, level: 900);
      return ApiResult.failure('Cannot connect to server.');
    } catch (e) {
      dev.log('updateNote() unexpected: $e', name: _tag, level: 900);
      return ApiResult.failure('Failed to update note.');
    }
  }

  /// Delete a note and its associated files.
  ///
  /// Returns an [ApiResult] whose [data] is `true` on success, `null` on failure.
  static Future<ApiResult<bool>> deleteNote(int id) async {
    dev.log('deleteNote() id=$id', name: _tag);
    try {
      final res = await http.delete(
        Uri.parse('$_base/notes/$id'),
        headers: await _authHeaders(),
      );
      _decode(res, 'deleteNote');
      dev.log('deleteNote() success id=$id', name: _tag);
      return ApiResult.success(true);
    } on ApiException catch (e) {
      return ApiResult.failure(e.message);
    } on SocketException {
      dev.log('deleteNote() network error', name: _tag, level: 900);
      return ApiResult.failure('Cannot connect to server.');
    } catch (e) {
      dev.log('deleteNote() unexpected: $e', name: _tag, level: 900);
      return ApiResult.failure('Failed to delete note.');
    }
  }

  // ─────────────────────────────────────────────────────────────
  // Files
  // ─────────────────────────────────────────────────────────────

  /// Upload a [file] and attach it to an existing note.
  ///
  /// Returns an [ApiResult] whose [data] is the raw JSON map of the new file record.
  static Future<ApiResult<Map<String, dynamic>>> uploadFile(
      int noteId, XFile file) async {
    dev.log('uploadFile() noteId=$noteId path=${file.path}', name: _tag);
    try {
      final token = await getToken();
      final request = http.MultipartRequest(
        'POST',
        Uri.parse('$_base/notes/$noteId/files'),
      )
        ..headers['Authorization'] = 'Bearer $token';
      if (kIsWeb) {
        final bytes = await file.readAsBytes();
        request.files.add(http.MultipartFile.fromBytes(
          'file',
          bytes,
          filename: file.name,
        ));
      } else {
        request.files.add(await http.MultipartFile.fromPath('file', file.path, filename: file.name));
      }

      final streamed = await request.send();
      final res = await http.Response.fromStream(streamed);
      final body = _decode(res, 'uploadFile');
      dev.log('uploadFile() success', name: _tag);
      return ApiResult.success(body);
    } on ApiException catch (e) {
      return ApiResult.failure(e.message);
    } on SocketException {
      dev.log('uploadFile() network error', name: _tag, level: 900);
      return ApiResult.failure('Cannot connect to server.');
    } catch (e) {
      dev.log('uploadFile() unexpected: $e', name: _tag, level: 900);
      return ApiResult.failure('Failed to upload file.');
    }
  }

  /// Delete a file record (also removes the physical file server-side).
  ///
  /// Returns an [ApiResult] whose [data] is `true` on success.
  static Future<ApiResult<bool>> deleteFile(int fileId) async {
    dev.log('deleteFile() fileId=$fileId', name: _tag);
    try {
      final res = await http.delete(
        Uri.parse('$_base/files/$fileId'),
        headers: await _authHeaders(),
      );
      _decode(res, 'deleteFile');
      dev.log('deleteFile() success fileId=$fileId', name: _tag);
      return ApiResult.success(true);
    } on ApiException catch (e) {
      return ApiResult.failure(e.message);
    } on SocketException {
      dev.log('deleteFile() network error', name: _tag, level: 900);
      return ApiResult.failure('Cannot connect to server.');
    } catch (e) {
      dev.log('deleteFile() unexpected: $e', name: _tag, level: 900);
      return ApiResult.failure('Failed to delete file.');
    }
  }

  /// Download a file from the server.
  ///
  /// Returns an [ApiResult] whose [data] is the file bytes
  static Future<ApiResult<Uint8List>> downloadFile(String filePath, String fileName) async {
    dev.log('downloadFile() filePath=$filePath fileName=$fileName', name: _tag);
    try {
      final res = await http.get(Uri.parse('http://localhost:5000/$filePath'));
      if (res.statusCode >= 400) {
        throw ApiException('Failed to download file', res.statusCode);
      }
      return ApiResult.success(res.bodyBytes);
    } on ApiException catch (e) {
      return ApiResult.failure(e.message);
    } on SocketException {
      dev.log('downloadFile() network error', name: _tag, level: 900);
      return ApiResult.failure('Cannot connect to server.');
    } catch (e) {
      dev.log('downloadFile() unexpected: $e', name: _tag, level: 900);
      return ApiResult.failure('Failed to download file.');
    }
  }

  // ─────────────────────────────────────────────────────────────
  // Shared Notes
  // ─────────────────────────────────────────────────────────────

  /// Share a note with one or more recipients by email.
  ///
  /// Returns an [ApiResult] whose data is `{ 'message': String, 'shared_count': int }`.
  static Future<ApiResult<Map<String, dynamic>>> shareNote(
      int noteId, List<String> recipientEmails) async {
    dev.log('shareNote() noteId=$noteId emails=$recipientEmails', name: _tag);
    try {
      final res = await http.post(
        Uri.parse('$_base/notes/$noteId/share'),
        headers: await _authHeaders(),
        body: jsonEncode({'recipient_emails': recipientEmails}),
      );
      final body = _decode(res, 'shareNote');
      dev.log('shareNote() success', name: _tag);
      return ApiResult.success(body);
    } on ApiException catch (e) {
      return ApiResult.failure(e.message);
    } on SocketException {
      dev.log('shareNote() network error', name: _tag, level: 900);
      return ApiResult.failure('Cannot connect to server.');
    } catch (e) {
      dev.log('shareNote() unexpected: $e', name: _tag, level: 900);
      return ApiResult.failure('Failed to share note.');
    }
  }

  /// Fetch all notes shared with the current user.
  ///
  /// Returns an [ApiResult] whose data is a list of shared note maps.
  static Future<ApiResult<List<Map<String, dynamic>>>> getSharedNotes() async {
    dev.log('getSharedNotes()', name: _tag);
    try {
      final res = await http.get(
        Uri.parse('$_base/shared-notes'),
        headers: await _authHeaders(),
      );
      final body = _decode(res, 'getSharedNotes');
      final rawList = body['notes'] as List<dynamic>;
      final notes = rawList.map((e) => e as Map<String, dynamic>).toList();
      dev.log('getSharedNotes() returned ${notes.length} note(s)', name: _tag);
      return ApiResult.success(notes);
    } on ApiException catch (e) {
      return ApiResult.failure(e.message);
    } on SocketException {
      dev.log('getSharedNotes() network error', name: _tag, level: 900);
      return ApiResult.failure('Cannot connect to server.');
    } catch (e) {
      dev.log('getSharedNotes() unexpected: $e', name: _tag, level: 900);
      return ApiResult.failure('Failed to load shared notes.');
    }
  }

  /// Copy a note to the current user's notes.
  ///
  /// Returns an [ApiResult] whose data is `{ 'message': String, 'note_id': int, 'note': Map }`.
  static Future<ApiResult<Map<String, dynamic>>> copyNote(int noteId) async {
    dev.log('copyNote() noteId=$noteId', name: _tag);
    try {
      final res = await http.post(
        Uri.parse('$_base/notes/$noteId/copy'),
        headers: await _authHeaders(),
      );
      final body = _decode(res, 'copyNote');
      dev.log('copyNote() success', name: _tag);
      return ApiResult.success(body);
    } on ApiException catch (e) {
      return ApiResult.failure(e.message);
    } on SocketException {
      dev.log('copyNote() network error', name: _tag, level: 900);
      return ApiResult.failure('Cannot connect to server.');
    } catch (e) {
      dev.log('copyNote() unexpected: $e', name: _tag, level: 900);
      return ApiResult.failure('Failed to copy note.');
    }
  }
}
