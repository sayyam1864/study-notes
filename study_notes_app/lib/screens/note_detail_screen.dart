
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'dart:html' as html if (dart.library.html) 'dart:html';
import '../models/note_model.dart';
import '../services/api_service.dart';
import '../widgets/glassmorphic_card.dart';
import '../widgets/gradient_button.dart';
import 'add_note_screen.dart';

class NoteDetailScreen extends StatefulWidget {
  final NoteModel note;

  const NoteDetailScreen({super.key, required this.note});

  @override
  State<NoteDetailScreen> createState() => _NoteDetailScreenState();
}

class _NoteDetailScreenState extends State<NoteDetailScreen> {
  bool _loading = false;
  final Set<int> _downloadingFiles = {};

  Future<void> _downloadFile(String filePath, String fileName) async {
    setState(() {
      _downloadingFiles.add(filePath.hashCode);
    });
    final result = await ApiService.downloadFile(filePath, fileName);
    if (!mounted) return;
    setState(() {
      _downloadingFiles.remove(filePath.hashCode);
    });
    if (result.ok) {
      try {
        if (kIsWeb) {
          final blob = html.Blob([result.data]);
          final url = html.Url.createObjectUrlFromBlob(blob);
          html.AnchorElement(href: url)
            ..setAttribute('download', fileName)
            ..click();
          html.Url.revokeObjectUrl(url);
          if (mounted) {
            _showMessage('Downloaded $fileName');
          }
        } else {
          if (mounted) {
            _showMessage('Downloaded $fileName');
          }
        }
      } catch (e) {
        if (mounted) {
          _showMessage('Failed to save file: $e', isError: true);
        }
      }
    } else {
      _showMessage(result.error ?? 'Failed to download file', isError: true);
    }
  }

  Future<void> _deleteNote() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Theme.of(context).colorScheme.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text('Delete Note', style: GoogleFonts.poppins(fontWeight: FontWeight.bold)),
        content: Text('Are you sure you want to delete "${widget.note.title}"?'),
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
      setState(() => _loading = true);
      final result = await ApiService.deleteNote(widget.note.id);
      if (!mounted) return;
      if (result.ok) {
        Navigator.of(context).pop(true);
      } else {
        setState(() => _loading = false);
        _showMessage(result.error ?? 'Failed to delete note', isError: true);
      }
    }
  }

  Future<void> _shareNote() async {
    final emailController = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Theme.of(context).colorScheme.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text('Share Note', style: GoogleFonts.poppins(fontWeight: FontWeight.bold)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text('Enter emails to share with (comma-separated)'),
            const SizedBox(height: 12),
            GlassmorphicCard(
              borderRadius: 16,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              showBorder: false,
              child: TextField(
                controller: emailController,
                decoration: const InputDecoration(
                  hintText: 'alice@example.com, bob@example.com',
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  errorBorder: InputBorder.none,
                  focusedErrorBorder: InputBorder.none,
                  filled: false,
                ),
                keyboardType: TextInputType.emailAddress,
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text('Cancel', style: GoogleFonts.poppins()),
          ),
          GradientButton(
            text: 'Share',
            onPressed: () => Navigator.pop(ctx, true),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      final emails = emailController.text
          .split(',')
          .map((e) => e.trim().toLowerCase())
          .where((e) => e.isNotEmpty)
          .toList();
      if (emails.isEmpty) {
        if (mounted) {
          _showMessage('Please enter at least one email address', isError: true);
        }
        return;
      }
      setState(() => _loading = true);
      final result = await ApiService.shareNote(widget.note.id, emails);
      if (!mounted) return;
      if (result.ok) {
        final sharedCount = result.data!['shared_count'] as int;
        _showMessage('Note shared with $sharedCount person(s)!');
      } else {
        _showMessage(result.error ?? 'Failed to share note', isError: true);
      }
      setState(() => _loading = false);
    }
  }

  String _formatDate(String dateStr) {
    try {
      final date = DateTime.parse(dateStr);
      return '${date.day}/${date.month}/${date.year} at ${date.hour}:${date.minute.toString().padLeft(2, '0')}';
    } catch (e) {
      return '';
    }
  }

  void _showMessage(String message, {bool isError = false}) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message, style: GoogleFonts.poppins()),
          backgroundColor: isError ? const Color(0xFFEF4444) : const Color(0xFF22C55E),
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.note.title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: GoogleFonts.poppins(fontWeight: FontWeight.bold),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.share_outlined, size: 28),
            onPressed: _shareNote,
            tooltip: 'Share note',
          ),
          if (_loading)
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 16),
              child: SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2)),
            ),
          IconButton(
            icon: const Icon(Icons.delete_outline, size: 28, color: Color(0xFFEF4444)),
            onPressed: _deleteNote,
            tooltip: 'Delete note',
          ),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              GlassmorphicCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Created',
                      style: textTheme.labelMedium?.copyWith(color: cs.onSurfaceVariant),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _formatDate(widget.note.createdAt),
                      style: textTheme.bodyMedium,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
              Text(
                'Title',
                style: textTheme.labelLarge?.copyWith(color: cs.onSurfaceVariant),
              ),
              const SizedBox(height: 8),
              GlassmorphicCard(
                child: Text(
                  widget.note.title,
                  style: textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold),
                ),
              ),
              if (widget.note.content.isNotEmpty) ...[
                const SizedBox(height: 24),
                Text(
                  'Content',
                  style: textTheme.labelLarge?.copyWith(color: cs.onSurfaceVariant),
                ),
                const SizedBox(height: 8),
                GlassmorphicCard(
                  child: Text(
                    widget.note.content,
                    style: textTheme.bodyLarge,
                  ),
                ),
              ],
              if (widget.note.files.isNotEmpty) ...[
                const SizedBox(height: 24),
                Text(
                  'Attachments',
                  style: textTheme.labelLarge?.copyWith(color: cs.onSurfaceVariant),
                ),
                const SizedBox(height: 8),
                ...widget.note.files.map((file) {
                  final fileName = file.filePath.split('/').last;
                  final isPdf = file.fileType == 'pdf';
                  final isDownloading = _downloadingFiles.contains(file.filePath.hashCode);
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: GlassmorphicCard(
                      child: Row(
                        children: [
                          CircleAvatar(
                            backgroundColor: cs.primaryContainer,
                            child: Icon(
                              isPdf ? Icons.picture_as_pdf : Icons.image_outlined,
                              color: cs.primary,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              fileName,
                              style: textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          if (isDownloading)
                            const Padding(
                              padding: EdgeInsets.symmetric(horizontal: 16),
                              child: SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)),
                            )
                          else
                            IconButton(
                              icon: const Icon(Icons.download_outlined),
                              onPressed: () => _downloadFile(file.filePath, fileName),
                              tooltip: 'Download',
                            ),
                        ],
                      ),
                    ),
                  );
                }),
              ],
            ],
          ),
        ),
      ),
      floatingActionButton: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 200),
        child: GradientButton(
          text: 'Edit Note',
          icon: Icons.edit_outlined,
          onPressed: () async {
            final updated = await Navigator.of(context).push(
              PageRouteBuilder(
                pageBuilder: (_, __, ___) => AddNoteScreen(existingNote: widget.note),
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
              if (mounted) {
                Navigator.of(context).pop(true);
              }
            }
          },
        ),
      ),
    );
  }
}
