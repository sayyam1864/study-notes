
import 'dart:typed_data';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:file_picker/file_picker.dart';
import 'package:camera/camera.dart';
import '../models/note_model.dart';
import '../services/api_service.dart';
import '../widgets/glassmorphic_card.dart';
import '../widgets/gradient_button.dart';

class AddNoteScreen extends StatefulWidget {
  final NoteModel? existingNote;

  const AddNoteScreen({super.key, this.existingNote});

  @override
  State<AddNoteScreen> createState() => _AddNoteScreenState();
}

class _AddNoteScreenState extends State<AddNoteScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _titleCtrl;
  late final TextEditingController _contentCtrl;

  final List<PlatformFile> _pickedFiles = [];
  bool _loading = false;

  bool get _isEditing => widget.existingNote != null;
  bool get _canAddMoreFiles => _pickedFiles.length < 3;

  @override
  void initState() {
    super.initState();
    _titleCtrl = TextEditingController(text: widget.existingNote?.title ?? '');
    _contentCtrl = TextEditingController(text: widget.existingNote?.content ?? '');
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _contentCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickImage() async {
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.image,
        withData: true,
      );
      if (result != null && result.files.isNotEmpty && _canAddMoreFiles) {
        setState(() {
          _pickedFiles.add(result.files.first);
        });
      }
    } catch (e) {
      if (mounted) {
        _showMessage('Failed to pick image: $e', isError: true);
      }
    }
  }

  Future<void> _pickPdf() async {
    if (!_canAddMoreFiles) return;
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['pdf'],
        withData: true,
      );
      if (result != null && result.files.isNotEmpty) {
        setState(() {
          _pickedFiles.add(result.files.first);
        });
      }
    } catch (e) {
      if (mounted) {
        _showMessage('Failed to pick PDF: $e', isError: true);
      }
    }
  }

  Future<void> _openCamera() async {
    try {
      final cameras = await availableCameras();
      if (cameras.isEmpty) {
        if (mounted) {
          _showMessage('No cameras available', isError: true);
        }
        return;
      }
      if (!mounted) return;
      final XFile? capturedImage = await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (context) => CameraScreen(camera: cameras.first),
        ),
      );
      if (capturedImage != null && _canAddMoreFiles && mounted) {
        final bytes = await capturedImage.readAsBytes();
        setState(() {
          _pickedFiles.add(
            PlatformFile(
              name: capturedImage.name,
              bytes: bytes,
              size: bytes.length,
            ),
          );
        });
      }
    } catch (e) {
      if (mounted) {
        _showMessage('Failed to open camera: $e', isError: true);
      }
    }
  }

  void _removeFile(int index) {
    setState(() {
      _pickedFiles.removeAt(index);
    });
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

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    if (_contentCtrl.text.trim().isEmpty && _pickedFiles.isEmpty) {
      _showMessage('Please add some content or at least one file', isError: true);
      return;
    }
    setState(() => _loading = true);
    try {
      if (_isEditing) {
        final updateResult = await ApiService.updateNote(
          widget.existingNote!.id,
          title: _titleCtrl.text.trim(),
          content: _contentCtrl.text.trim(),
        );
        if (!updateResult.ok) {
          throw Exception(updateResult.error);
        }
        for (final file in _pickedFiles) {
          final xfile = XFile.fromData(
            file.bytes!,
            name: file.name,
            mimeType: file.extension == 'pdf' ? 'application/pdf' : 'image/${file.extension}',
          );
          final uploadResult = await ApiService.uploadFile(widget.existingNote!.id, xfile);
          if (!uploadResult.ok) {
            throw Exception(uploadResult.error);
          }
        }
      } else {
        final createResult = await ApiService.addNote(
          title: _titleCtrl.text.trim(),
          content: _contentCtrl.text.trim(),
          files: _pickedFiles.isNotEmpty
              ? _pickedFiles
                  .map((file) => XFile.fromData(
                        file.bytes!,
                        name: file.name,
                        mimeType: file.extension == 'pdf' ? 'application/pdf' : 'image/${file.extension}',
                      ))
                  .toList()
              : null,
        );
        if (!createResult.ok) {
          throw Exception(createResult.error);
        }
      }
      if (!mounted) return;
      _showMessage('Note saved successfully');
      Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) {
        _showMessage('Failed to save note: $e', isError: true);
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(
        title: Text(_isEditing ? 'Edit Note' : 'New Note', style: GoogleFonts.poppins(fontWeight: FontWeight.bold)),
        actions: [
          if (_loading)
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 16),
              child: SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2)),
            )
          else
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 120),
                child: GradientButton(
                  text: 'Save',
                  icon: Icons.save_outlined,
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  onPressed: _save,
                ),
              ),
            ),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                GlassmorphicCard(
                  child: TextFormField(
                    controller: _titleCtrl,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: InputDecoration(
                      labelText: 'Title *',
                      prefixIcon: Icon(Icons.title_outlined, color: cs.onSurfaceVariant),
                      border: InputBorder.none,
                    ),
                    style: textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold),
                    validator: (v) => (v == null || v.trim().isEmpty) ? 'Title is required' : null,
                  ),
                ),
                const SizedBox(height: 16),
                GlassmorphicCard(
                  child: TextFormField(
                    controller: _contentCtrl,
                    minLines: 6,
                    maxLines: null,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: InputDecoration(
                      labelText: 'Content',
                      prefixIcon: Icon(Icons.notes_outlined, color: cs.onSurfaceVariant),
                      alignLabelWithHint: true,
                      border: InputBorder.none,
                    ),
                    style: textTheme.bodyLarge,
                  ),
                ),
                const SizedBox(height: 24),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Attachments (${_pickedFiles.length}/3)',
                      style: textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                    ),
                    if (_canAddMoreFiles)
                      IconButton.filledTonal(
                        onPressed: () => _showAttachmentOptions(),
                        icon: const Icon(Icons.add),
                        tooltip: 'Add attachment',
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                ..._pickedFiles.asMap().entries.map((entry) {
                  final index = entry.key;
                  final file = entry.value;
                  final isPdf = file.extension?.toLowerCase() == 'pdf';
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: GlassmorphicCard(
                      child: Row(
                        children: [
                          CircleAvatar(
                            backgroundColor: cs.secondaryContainer,
                            child: Icon(
                              isPdf ? Icons.picture_as_pdf : Icons.image_outlined,
                              color: cs.secondary,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  file.name,
                                  style: textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                Text(
                                  '${(file.size / 1024).toStringAsFixed(1)} KB',
                                  style: textTheme.bodySmall?.copyWith(color: cs.onSurfaceVariant),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            icon: const Icon(Icons.close_outlined, color: Color(0xFFEF4444)),
                            onPressed: () => _removeFile(index),
                            tooltip: 'Remove',
                          ),
                        ],
                      ),
                    ),
                  );
                }),
                if (_canAddMoreFiles && _pickedFiles.isEmpty)
                  GlassmorphicCard(
                    gradientColors: [
                      cs.primary.withOpacity(0.08),
                      cs.secondary.withOpacity(0.05),
                    ],
                    child: InkWell(
                      onTap: _showAttachmentOptions,
                      borderRadius: BorderRadius.circular(16),
                      child: Padding(
                        padding: const EdgeInsets.all(32),
                        child: Column(
                          children: [
                            Icon(Icons.attach_file_outlined, size: 48, color: cs.onSurfaceVariant),
                            const SizedBox(height: 12),
                            Text(
                              'Tap to add attachments',
                              style: textTheme.bodyMedium?.copyWith(color: cs.onSurfaceVariant),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                if (_isEditing && widget.existingNote!.files.isNotEmpty) ...[
                  const SizedBox(height: 24),
                  Text(
                    'Existing Files',
                    style: textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 12),
                  ...widget.existingNote!.files.map((file) {
                    final fileName = file.filePath.split('/').last;
                    final isPdf = file.fileType == 'pdf';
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
      ),
    );
  }

  void _showAttachmentOptions() {
    showModalBottomSheet(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Add Attachment',
                style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 24),
              Row(
                children: [
                  Expanded(
                    child: GradientButton(
                      text: 'Take Photo',
                      icon: Icons.camera_alt_outlined,
                      onPressed: () {
                        Navigator.pop(ctx);
                        _openCamera();
                      },
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: GradientButton(
                      text: 'Gallery',
                      icon: Icons.photo_library_outlined,
                      onPressed: () {
                        Navigator.pop(ctx);
                        _pickImage();
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              GradientButton(
                text: 'PDF File',
                icon: Icons.picture_as_pdf_outlined,
                onPressed: () {
                  Navigator.pop(ctx);
                  _pickPdf();
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class CameraScreen extends StatefulWidget {
  final CameraDescription camera;

  const CameraScreen({super.key, required this.camera});

  @override
  State<CameraScreen> createState() => _CameraScreenState();
}

class _CameraScreenState extends State<CameraScreen> {
  late CameraController _controller;
  late Future<void> _initializeControllerFuture;

  @override
  void initState() {
    super.initState();
    _controller = CameraController(
      widget.camera,
      ResolutionPreset.medium,
      imageFormatGroup: ImageFormatGroup.jpeg,
    );
    _initializeControllerFuture = _controller.initialize();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _takePicture() async {
    try {
      await _initializeControllerFuture;
      final image = await _controller.takePicture();
      if (mounted) {
        Navigator.of(context).pop(image);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to take picture: $e'),
            backgroundColor: const Color(0xFFEF4444),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Take Photo', style: GoogleFonts.poppins(fontWeight: FontWeight.bold)),
      ),
      body: FutureBuilder<void>(
        future: _initializeControllerFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.done) {
            return CameraPreview(_controller);
          } else {
            return const Center(child: CircularProgressIndicator());
          }
        },
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: _takePicture,
        child: const Icon(Icons.camera),
      ),
    );
  }
}

