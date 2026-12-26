import 'dart:async';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:flutter_quill/flutter_quill.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../../core/api_client.dart';
import '../../core/format.dart';
import '../../models/models.dart';
import '../../state/notes_store.dart';
import '../../theme/app_theme.dart';
import '../../ui.dart';
import '../../widgets/app_shell.dart';
import '../../widgets/attachments.dart';
import '../../widgets/buttons.dart';
import '../../widgets/feedback.dart';
import '../../widgets/glass.dart';
import '../../widgets/rich_text.dart';
import '../../widgets/subject_widgets.dart';
import '../not_found_screen.dart';

const _maxFiles = 3;
const _maxFileBytes = 4 * 1024 * 1024; // must match the backend's MAX_UPLOAD_MB
const _allowedExt = ['jpg', 'jpeg', 'png', 'gif', 'webp', 'pdf'];

/// Create a note (noteId == null) or edit an existing one.
class NoteEditorScreen extends StatefulWidget {
  const NoteEditorScreen({super.key, this.noteId, this.initialSubjectId});

  final int? noteId;
  final int? initialSubjectId;

  @override
  State<NoteEditorScreen> createState() => _NoteEditorScreenState();
}

class _NoteEditorScreenState extends State<NoteEditorScreen> {
  final _title = TextEditingController();
  final _editorFocus = FocusNode();
  final _editorScroll = ScrollController();
  QuillController? _controller;
  StreamSubscription<DocChange>? _docSub;

  Note? _original;
  int? _subjectId;
  final List<PendingFile> _pending = [];
  final Set<int> _removed = {};

  bool _dirty = false;
  bool _saving = false;
  bool _notFound = false;
  String? _loadError;
  String? _titleError;
  int _words = 0;

  bool get _isNew => widget.noteId == null;

  List<Attachment> get _keptFiles => (_original?.files ?? const []).where((f) => !_removed.contains(f.id)).toList();
  int get _fileCount => _keptFiles.length + _pending.length;

  @override
  void initState() {
    super.initState();
    _subjectId = widget.initialSubjectId;
    if (_isNew) {
      _initEditor(null);
    } else {
      final existing = context.read<NotesStore>().noteById(widget.noteId!);
      existing != null ? _initEditor(existing) : _load();
    }
  }

  Future<void> _load() async {
    try {
      final note = await context.read<NotesStore>().fetchNote(widget.noteId!);
      if (mounted) setState(() => _initEditor(note));
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => e.statusCode == 404 || e.statusCode == 403 ? _notFound = true : _loadError = e.message);
    }
  }

  void _initEditor(Note? note) {
    _original = note;
    if (note != null) {
      _title.text = note.title;
      _subjectId = note.subjectId;
    }
    _controller = QuillController(
      document: documentFrom(note?.contentDelta, note?.content ?? ''),
      selection: const TextSelection.collapsed(offset: 0),
    );
    _words = _countWords();
    _docSub = _controller!.document.changes.listen((_) {
      final words = _countWords();
      if (!_dirty || words != _words) {
        setState(() {
          _dirty = true;
          _words = words;
        });
      }
    });
  }

  int _countWords() {
    final t = _controller?.document.toPlainText().trim() ?? '';
    return t.isEmpty ? 0 : t.split(RegExp(r'\s+')).length;
  }

  void _markDirty() {
    if (!_dirty) setState(() => _dirty = true);
  }

  @override
  void dispose() {
    _docSub?.cancel();
    _controller?.dispose();
    _title.dispose();
    _editorFocus.dispose();
    _editorScroll.dispose();
    super.dispose();
  }

  // ── Saving ─────────────────────────────────────────────────────────────

  Future<void> _save() async {
    if (_saving || _controller == null) return;
    final title = _title.text.trim();
    if (title.isEmpty) {
      setState(() => _titleError = 'Give your note a title.');
      return;
    }
    setState(() {
      _saving = true;
      _titleError = null;
    });
    final store = context.read<NotesStore>();
    final doc = _controller!.document;
    try {
      final note = await store.saveNote(
        id: widget.noteId,
        title: title,
        delta: doc.toDelta().toJson(),
        plainText: doc.toPlainText().trim(),
        subjectId: _subjectId,
        newFiles: List.of(_pending),
        removedFileIds: _removed.toList(),
      );
      if (!mounted) return;
      _dirty = false;
      showToast(context, _isNew ? 'Note created' : 'Changes saved');
      _isNew ? context.go('/notes/${note.id}') : context.pop();
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      showToast(context, e.message, type: ToastType.error);
      // If the note itself was saved but an upload failed, don't lose the note.
      if (e.message.startsWith('Note saved')) {
        _dirty = false;
        _isNew ? context.go('/notes') : context.pop();
      }
    }
  }

  Future<void> _leave() async {
    if (_dirty) {
      final discard = await confirmDialog(
        context,
        title: 'Discard changes?',
        message: "You have unsaved changes. If you leave now they'll be lost.",
        confirmLabel: 'Discard',
        destructive: true,
        icon: Icons.warning_amber_rounded,
      );
      if (!discard || !mounted) return;
      _dirty = false;
    }
    if (context.canPop()) {
      context.pop();
    } else {
      context.go(_isNew ? '/notes' : '/notes/${widget.noteId}');
    }
  }

  // ── Attachments ────────────────────────────────────────────────────────

  bool _accept(String name, int size) {
    final ext = name.contains('.') ? name.split('.').last.toLowerCase() : '';
    if (!_allowedExt.contains(ext)) {
      showToast(context, '$name: only images (JPG, PNG, GIF, WebP) and PDFs are supported.', type: ToastType.error);
      return false;
    }
    if (size > _maxFileBytes) {
      showToast(context, '$name is ${formatBytes(size)}. The limit is ${formatBytes(_maxFileBytes)}.', type: ToastType.error);
      return false;
    }
    if (_fileCount >= _maxFiles) {
      showToast(context, 'A note can have up to $_maxFiles attachments.', type: ToastType.error);
      return false;
    }
    return true;
  }

  Future<void> _pickFiles() async {
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: _allowedExt,
        allowMultiple: true,
        withData: true,
      );
      if (result == null) return;
      for (final f in result.files) {
        if (f.bytes == null) continue;
        if (!_accept(f.name, f.size)) break;
        setState(() => _pending.add(PendingFile(name: f.name, bytes: f.bytes!)));
        _markDirty();
      }
    } catch (e) {
      if (mounted) showToast(context, "Couldn't open the file picker.", type: ToastType.error);
    }
  }

  Future<void> _takePhoto() async {
    try {
      final shot = await ImagePicker().pickImage(source: ImageSource.camera, maxWidth: 2400, imageQuality: 85);
      if (shot == null) return;
      final bytes = await shot.readAsBytes();
      final name = shot.name.contains('.') ? shot.name : 'photo-${DateTime.now().millisecondsSinceEpoch}.jpg';
      if (!mounted || !_accept(name, bytes.length)) return;
      setState(() => _pending.add(PendingFile(name: name, bytes: bytes)));
      _markDirty();
    } catch (e) {
      if (mounted) showToast(context, "Couldn't access the camera.", type: ToastType.error);
    }
  }

  // ── UI ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    if (_notFound) return const NotFoundScreen(title: 'Note not found');
    if (_loadError != null) {
      return Scaffold(
          body: ErrorState(
              message: _loadError!,
              onRetry: () {
                setState(() => _loadError = null);
                _load();
              }));
    }
    if (_controller == null) return const Scaffold(body: Center(child: CircularProgressIndicator()));

    final mobile = Breakpoints.isMobile(context);
    return PopScope(
      canPop: !_dirty,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _leave();
      },
      child: CallbackShortcuts(
        bindings: {
          const SingleActivator(LogicalKeyboardKey.keyS, control: true): _save,
          const SingleActivator(LogicalKeyboardKey.keyS, meta: true): _save,
        },
        child: Scaffold(
          body: SafeArea(
            child: Column(
              children: [
                _topBar(context, mobile),
                _toolbar(context, mobile),
                Expanded(
                  child: SingleChildScrollView(
                    controller: _editorScroll,
                    padding: EdgeInsets.fromLTRB(mobile ? 12 : 28, 16, mobile ? 12 : 28, 48),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 900),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            _subjectButton(context),
                            const SizedBox(height: 10),
                            _titleField(context, mobile),
                            const SizedBox(height: 16),
                            _editor(context, mobile),
                            const SizedBox(height: 28),
                            _attachments(context, mobile),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _topBar(BuildContext context, bool mobile) {
    final text = Theme.of(context).textTheme;
    final a = context.aurora;
    return Padding(
      padding: EdgeInsets.fromLTRB(mobile ? 12 : 20, 10, mobile ? 12 : 20, 8),
      child: Row(
        children: [
          GlassIconButton(icon: Icons.close_rounded, tooltip: 'Close', onPressed: _leave),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(_isNew ? 'New note' : 'Edit note', style: text.titleMedium),
                Semantics(
                  liveRegion: true,
                  child: Text(
                    _dirty ? 'Unsaved changes · ${plural(_words, 'word')}' : plural(_words, 'word'),
                    style: text.bodySmall?.copyWith(color: _dirty ? a.warning : null),
                  ),
                ),
              ],
            ),
          ),
          if (!mobile) ...[
            Text('Ctrl+S', style: text.bodySmall),
            const SizedBox(width: 12),
          ],
          PrimaryButton(
            label: 'Save',
            icon: Icons.check_rounded,
            compact: true,
            loading: _saving,
            onPressed: _save,
          ),
        ],
      ),
    );
  }

  Widget _toolbar(BuildContext context, bool mobile) {
    final a = context.aurora;
    final toolbar = QuillSimpleToolbar(
      controller: _controller!,
      config: QuillSimpleToolbarConfig(
        // Always the Wrap layout: the library's single-row mode measures its
        // buttons up front and overflows by a few pixels. On phones the Wrap
        // sits in a horizontal scroll view, so it lays out as one scrolling row.
        multiRowsDisplay: true,
        showAlignmentButtons: true,
        showSearchButton: false,
        showSubscript: false,
        showSuperscript: false,
        showDirection: false,
        showSmallButton: false,
        showLineHeightButton: false,
        color: Colors.transparent,
        sectionDividerColor: a.glassBorder,
        toolbarIconAlignment: WrapAlignment.start,
        buttonOptions: const QuillSimpleToolbarButtonOptions(
          fontFamily: QuillToolbarFontFamilyButtonOptions(
            items: editorFonts,
            renderFontFamilies: false,
            defaultDisplayText: 'Font',
          ),
          fontSize: QuillToolbarFontSizeButtonOptions(
            items: editorFontSizes,
            defaultDisplayText: 'Size',
          ),
        ),
      ),
    );
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: mobile ? 8 : 20),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1100),
          child: GlassPanel(
            blur: true,
            strong: true,
            radius: 18,
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
            child: mobile ? _ScrollingToolbar(child: toolbar) : toolbar,
          ),
        ),
      ),
    );
  }

  Widget _subjectButton(BuildContext context) {
    final store = context.watch<NotesStore>();
    final subject = store.subjectById(_subjectId);
    final a = context.aurora;
    return Align(
      alignment: Alignment.centerLeft,
      child: Tooltip(
        message: 'Choose a subject',
        child: InkWell(
          borderRadius: BorderRadius.circular(99),
          onTap: () async {
            final (picked, id) = await pickSubject(context, current: _subjectId);
            if (picked && id != _subjectId) {
              setState(() => _subjectId = id);
              _markDirty();
            }
          },
          child: subject != null
              ? Row(mainAxisSize: MainAxisSize.min, children: [
                  SubjectPill(subject: subject),
                  const SizedBox(width: 4),
                  Icon(Icons.expand_more_rounded, size: 18, color: a.textMuted),
                ])
              : GlassPill(label: 'Add to a subject', icon: Icons.create_new_folder_outlined, color: a.textMuted),
        ),
      ),
    );
  }

  Widget _titleField(BuildContext context, bool mobile) {
    final text = Theme.of(context).textTheme;
    return TextField(
      controller: _title,
      autofocus: _isNew,
      maxLength: 255,
      // Long titles wrap instead of scrolling off-screen, but stay one line of
      // text: Enter moves to the editor and pasted line breaks are dropped.
      minLines: 1,
      maxLines: null,
      keyboardType: TextInputType.text,
      inputFormatters: [FilteringTextInputFormatter.deny(RegExp(r'[\r\n]'))],
      textCapitalization: TextCapitalization.sentences,
      textInputAction: TextInputAction.next,
      style: (mobile ? text.headlineMedium : text.headlineLarge),
      onChanged: (_) {
        _markDirty();
        if (_titleError != null) setState(() => _titleError = null);
      },
      onSubmitted: (_) => _editorFocus.requestFocus(),
      decoration: InputDecoration(
        hintText: 'Untitled note',
        hintStyle: (mobile ? text.headlineMedium : text.headlineLarge)?.copyWith(color: context.aurora.textMuted.withValues(alpha: 0.6)),
        errorText: _titleError,
        counterText: '',
        filled: false,
        border: InputBorder.none,
        enabledBorder: InputBorder.none,
        focusedBorder: InputBorder.none,
        errorBorder: InputBorder.none,
        focusedErrorBorder: InputBorder.none,
        contentPadding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
      ),
    );
  }

  Widget _editor(BuildContext context, bool mobile) {
    return GlassPanel(
      padding: EdgeInsets.zero,
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: mobile ? 280 : 420),
        child: GestureDetector(
          behavior: HitTestBehavior.translucent,
          onTap: () => _editorFocus.requestFocus(),
          child: QuillEditor(
            controller: _controller!,
            focusNode: _editorFocus,
            scrollController: _editorScroll,
            config: QuillEditorConfig(
              scrollable: false,
              placeholder: 'Start writing… Use the toolbar for headings, lists, colours and more.',
              padding: EdgeInsets.all(mobile ? 18 : 28),
              customStyles: editorStyles(context),
              customStyleBuilder: editorStyleBuilder,
            ),
          ),
        ),
      ),
    );
  }

  Widget _attachments(BuildContext context, bool mobile) {
    final text = Theme.of(context).textTheme;
    final a = context.aurora;
    final canAdd = _fileCount < _maxFiles;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(child: Text('Attachments  ·  $_fileCount/$_maxFiles', style: text.titleMedium)),
            if (canAdd && mobile) ...[
              GlassIconButton(icon: Icons.photo_camera_outlined, tooltip: 'Take a photo', onPressed: _takePhoto),
              const SizedBox(width: 8),
            ],
            if (canAdd) GhostButton(label: 'Add files', icon: Icons.attach_file_rounded, compact: true, onPressed: _pickFiles),
          ],
        ),
        const SizedBox(height: 4),
        Text('Images or PDFs, up to ${formatBytes(_maxFileBytes)} each.', style: text.bodySmall),
        const SizedBox(height: 14),
        if (_fileCount == 0)
          GlassPanel(
            onTap: _pickFiles,
            padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 20),
            borderColor: a.glassBorder,
            child: Column(
              children: [
                Icon(Icons.cloud_upload_outlined, size: 36, color: a.textMuted),
                const SizedBox(height: 10),
                Text('Attach slides, diagrams or photos of the whiteboard', style: text.bodyMedium, textAlign: TextAlign.center),
              ],
            ),
          ),
        for (final f in _keptFiles) ...[
          AttachmentTile(
            name: f.name,
            size: f.size,
            isPdf: !f.isImage,
            trailing: GlassIconButton(
              icon: Icons.delete_outline_rounded,
              tooltip: 'Remove ${f.name}',
              size: 38,
              color: a.danger,
              onPressed: () {
                setState(() => _removed.add(f.id));
                _markDirty();
              },
            ),
          ),
          const SizedBox(height: 10),
        ],
        for (final f in _pending) ...[
          AttachmentTile(
            name: f.name,
            size: f.size,
            isPdf: f.isPdf,
            badge: 'Uploads when you save',
            trailing: GlassIconButton(
              icon: Icons.close_rounded,
              tooltip: 'Remove ${f.name}',
              size: 38,
              onPressed: () => setState(() => _pending.remove(f)),
            ),
          ),
          const SizedBox(height: 10),
        ],
        if (_removed.isNotEmpty)
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () => setState(() => _removed.clear()),
              icon: const Icon(Icons.undo_rounded, size: 18),
              label: Text('Undo removing ${plural(_removed.length, 'attachment')}'),
            ),
          ),
      ],
    );
  }
}

/// One horizontally scrolling row of toolbar buttons, with the edges faded
/// so it is obvious there is more to scroll to.
class _ScrollingToolbar extends StatelessWidget {
  const _ScrollingToolbar({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return ShaderMask(
      blendMode: BlendMode.dstIn,
      shaderCallback: (rect) => const LinearGradient(
        colors: [Colors.transparent, Colors.black, Colors.black, Colors.transparent],
        stops: [0, 0.03, 0.92, 1],
      ).createShader(rect),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: child,
      ),
    );
  }
}
