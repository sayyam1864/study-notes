
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'dart:html' as html if (dart.library.html) 'dart:html';
import '../services/api_service.dart';
import '../widgets/glassmorphic_card.dart';
import '../widgets/gradient_button.dart';

class SharedNoteDetailScreen extends StatefulWidget {
  final int id;
  final String title;
  final String? content;
  final String sharedByEmail;
  final String sharedAt;
  final List<dynamic> files;

  const SharedNoteDetailScreen({
    super.key,
    required this.id,
    required this.title,
    this.content,
    required this.sharedByEmail,
    required this.sharedAt,
    required this.files,
  });

  @override
  State<SharedNoteDetailScreen> createState() => _SharedNoteDetailScreenState();
}

class _SharedNoteDetailScreenState extends State<SharedNoteDetailScreen> {
  bool _loading = false;
  bool _markedHelpful = false;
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

  Future<void> _copyNote() async {
    setState(() => _loading = true);
    final result = await ApiService.copyNote(widget.id);
    if (!mounted) return;
    if (result.ok) {
      _showMessage('Note copied to your notes!');
    } else {
      _showMessage(result.error ?? 'Failed to copy note', isError: true);
    }
    setState(() => _loading = false);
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
          widget.title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: GoogleFonts.poppins(fontWeight: FontWeight.bold),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              GlassmorphicCard(
                gradientColors: [
                  cs.secondary.withOpacity(0.12),
                  cs.tertiary.withOpacity(0.08),
                ],
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Shared by ${widget.sharedByEmail}',
                      style: textTheme.titleSmall?.copyWith(color: cs.onSurfaceVariant, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Shared at: ${widget.sharedAt}',
                      style: textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
              GlassmorphicCard(
                child: Text(
                  widget.title,
                  style: textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold),
                ),
              ),
              if (widget.content != null && widget.content!.isNotEmpty) ...[
                const SizedBox(height: 24),
                Text(
                  'Content',
                  style: textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                GlassmorphicCard(
                  child: Text(
                    widget.content!,
                    style: textTheme.bodyLarge,
                  ),
                ),
              ],
              if (widget.files.isNotEmpty) ...[
                const SizedBox(height: 24),
                Text(
                  'Attachments',
                  style: textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                ...widget.files.map((file) {
                  final filePath = file['file_path'] as String;
                  final fileName = filePath.split('/').last;
                  final fileType = file['file_type'] as String;
                  final isPdf = fileType == 'pdf';
                  final isDownloading = _downloadingFiles.contains(filePath.hashCode);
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
                              onPressed: () => _downloadFile(filePath, fileName),
                              tooltip: 'Download',
                            ),
                        ],
                      ),
                    ),
                  );
                }),
              ],
              const SizedBox(height: 24),
              Row(
                children: [
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: _markedHelpful
                          ? null
                          : () {
                              setState(() => _markedHelpful = true);
                              _showMessage('Marked as helpful!');
                            },
                      icon: const Icon(Icons.thumb_up_outlined),
                      label: Text(_markedHelpful ? 'Helpful' : 'Mark Helpful'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: !_markedHelpful
                          ? null
                          : () {
                              setState(() => _markedHelpful = false);
                            },
                      icon: const Icon(Icons.thumb_down_outlined),
                      label: const Text('Mark Not Helpful'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              GradientButton(
                text: 'Copy to My Notes',
                icon: Icons.copy_outlined,
                loading: _loading,
                onPressed: _loading ? null : _copyNote,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
